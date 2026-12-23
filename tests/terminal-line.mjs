import assert from 'node:assert/strict';
import test from 'node:test';
import { splitTerminalLine } from '../entry/src/main/ets/input/TerminalLine.ts';
import {
  TerminalInput, TerminalGesture, terminalGrid, shiftedKey, nextPoint, modifierCtrl, modifierShift, modifierAlt,
  keyboardRows, sideKeyHeight, terminalText, useSideKeyboard
} from '../entry/src/main/ets/input/TerminalInput.ts';

const run = (text, foreground = -1) => ({ text, foreground, background: -1, bold: false });

test('keep a colored prompt and wide characters together across style boundaries', () => {
  const runs = [run('目录\n'), run('debian', 0xffbb66), run(':~$ ')];
  assert.deepEqual(splitTerminalLine(runs), {
    history: [run('目录')], line: runs.slice(1), hasHistory: true
  });
});

test('keep blank lines and distinguish an empty editor from an empty screen', () => {
  assert.deepEqual(splitTerminalLine([run('\n\n')]), {
    history: [run('\n')], line: [], hasHistory: true
  });
  const prompt = [run('$ ')];
  assert.deepEqual(splitTerminalLine(prompt), { history: [], line: prompt, hasHistory: false });
});

function fixture() {
  const sent = [];
  const screen = {
    key(name, mask) {
      if (mask) return name + ':' + mask;
      return ({ Enter: '\r', Esc: '\x1b', Backspace: '\x7f', Tab: '\t', Left: '\x1b[D',
        PasteStart: '\x1b[200~', PasteEnd: '\x1b[201~' })[name] ?? name;
    }
  };
  const input = new TerminalInput(screen, text => { sent.push(text); return true; });
  return { input, sent };
}

test('one shot and locked modifiers compose without forwarding a draft or IME candidates', () => {
  const {input, sent} = fixture();
  input.insert('草稿');
  input.toggle('Ctrl', 10);
  assert.equal(input.mask(), modifierCtrl);
  input.insert('c');
  assert.deepEqual(sent, ['\x03']);
  assert.equal(input.draft, '');
  assert.equal(input.mask(), 0);
  input.toggle('Ctrl', 900);
  input.toggle('Ctrl', 1050);
  input.toggle('Alt', 1060);
  input.insert('T');
  input.insert('x');
  assert.deepEqual(sent.slice(-2), ['\x1b\x14','\x18']);
  assert.equal(input.locked, modifierCtrl);
  input.insert('候选词');
  assert.equal(input.draft, '候选词');
  assert.equal(sent.length, 3);
  input.toggle('Ctrl', 1200);
  input.toggle('Shift', 1300);
  input.press('Up');
  assert.equal(sent.at(-1), 'Up:' + modifierShift);
  assert.equal(input.draft, '候选词');
  assert.equal(input.mask(), 0);
  input.toggle('Alt', 1490);
  assert.equal(input.mask(), modifierAlt);
  input.press('Esc');
  assert.equal(sent.at(-1), '\x1b');
  assert.equal(input.mask(), 0);
});

test('line editing survives keyboard changes, reading and independent terminals', () => {
  const {input, sent} = fixture();
  input.insert('中🔬文');
  input.press('Left');
  input.press('Backspace');
  assert.equal(input.draft, '中文');
  input.toggle('Shift', 20);
  input.toggle('Shift', 50);
  input.pc = true;
  input.reading = true;
  assert(!input.press('Enter'));
  assert(!input.insert('ignored'));
  assert.deepEqual(sent, []);
  const other = fixture().input;
  assert.equal(other.mask(), 0);
  assert.equal(other.draft, '');
  assert(!other.pc && !other.reading);
  input.reading = false;
  input.insert('b');
  assert.equal(input.draft, '中B文');
  input.toggle('Shift', 91);
  input.select(1,2);
  input.insert('A');
  input.press('Enter');
  assert.deepEqual(sent, ['中A文\n']);
  input.insert('ls');
  input.press('Tab');
  assert.equal(sent.at(-1),'ls\t');
  assert.equal(input.draft,'');
});

test('live mode sends immediately, brackets paste once, never leaks a saved line', () => {
  const {input,sent} = fixture();
  input.insert('unfinished');
  input.screenMode(true);
  assert(input.live);
  input.insert('i');
  input.insert('中文');
  input.paste('红\r\n蓝');
  input.press('Backspace');
  input.press('Esc');
  input.insert(':');
  input.insert('q');
  input.press('Enter');
  assert.deepEqual(sent,['i','中文','\x1b[200~红\n蓝\x1b[201~','\x7f','\x1b',':','q','\r']);
  assert.equal(input.draft,'unfinished');
  input.live=false;
  input.screenMode(true);
  assert(!input.live);
  input.screenMode(false);
  assert(!input.live);
  assert.equal(input.draft,'unfinished');
});

test('failed sends are retryable, and pasted text is not a shortcut', () => {
  const input = new TerminalInput({key: () => '\t'}, () => false);
  input.paste('keep me');
  input.toggle('Ctrl', 1);
  assert(!input.insert('x'));
  assert.equal(input.mask(), modifierCtrl);
  input.toggle('Ctrl', 900);
  assert(!input.press('Enter'));
  assert(!input.press('Tab'));
  assert.equal(input.draft,'keep me');
  assert.equal(shiftedKey('1'),'!');
  assert.equal(shiftedKey('['),'{');
  assert.equal(shiftedKey('a'),'A');
});

test('both keyboard pages expose all PC characters and F1 to F12 exactly once', () => {
  const base = keyboardRows(false, false).flat();
  const symbols = keyboardRows(true, false).flat();
  const functions = keyboardRows(false, true).flat();
  for (let code=33;code<127;code++) {
    const key=String.fromCharCode(code);
    assert([...base,...symbols,...base.map(shiftedKey)].includes(key),key);
  }
  for(let index=1;index<=12;index++)assert.equal(functions.filter(key=>key==='F'+index).length,1);
  assert(base.includes('Backspace') && base.includes('PgUp') && base.includes('Enter'));
});

test('pasting does not invoke modifiers, submit a line or inject terminal controls', () => {
  const {input, sent} = fixture();
  input.toggle('Ctrl', 7);
  assert(input.paste('c'));
  assert.equal(input.mask(), 0);
  assert(!input.paste('\x03'));
  assert.equal(input.draft, 'c');
  input.live = true;
  assert(!input.insert('line\x1b[201~'));
  assert(!input.paste('text\x04'));
  assert.deepEqual(sent, []);
  const raw = new TerminalInput({key: () => ''}, text => {sent.push(text); return true;});
  raw.live = true;
  assert(!raw.paste('a\r\nb'));
  assert(!raw.paste('a\tb'));
  assert(raw.paste('中文'));
  assert.deepEqual(sent, ['中文']);
});

test('moving across a selection or a supplementary code point preserves the full character', () => {
  const {input, sent} = fixture();
  input.setDraft('a🐚z', 1);
  assert.equal(nextPoint(input.draft, 1), 3);
  input.press('Right');
  assert.equal(input.start, 3);
  input.select(1, 3);
  input.press('Left');
  assert.equal(input.end, 1);
  input.press('Del');
  assert.equal(input.draft, 'az');
  input.select(2, 0);
  input.press('Right');
  assert.equal(input.start, 2);
  assert.deepEqual(sent, []);
});

test('a single selectable transcript spans history, live rows, styles, blank lines and wide glyphs', () => {
  const history = [run('上页\n'), run('hello', 0x234567), run('🐚\n\n')];
  const cells = [{text: '新', row: 0}, {text:'输出', row: 0}, {text:'尾行', row: 2}];
  const text = terminalText(cells, 2, history);
  assert.equal(text, '上页\nhello🐚\n\n新输出\n\n尾行');
  const start = text.indexOf('hello');
  for (const [a,b] of [[start,text.length], [text.length,start]]) {
    assert.equal(text.slice(Math.min(a,b),Math.max(a,b)), 'hello🐚\n\n新输出\n\n尾行');
  }
  assert.equal(terminalText([], 0, [run('line\n')]), 'line\n');
  assert.equal(terminalText([], 0), '');
});

test('collapsed keyboard needs explicit paging and never applies modifiers or sends the draft', () => {
  const {input,sent} = fixture();
  input.setDraft('保留',1);
  input.toggle('Shift',100);
  input.toggle('Shift',120);
  input.toggle('Ctrl',200);
  input.setReading(true);
  assert(!input.browse('PgUp'));
  assert(!input.press('Enter'));
  input.paging = true;
  assert(!input.browse('Enter'));
  assert(!input.browse('Ctrl+C'));
  assert(input.browse('PgUp'));
  assert(input.browse('PgDn'));
  assert(input.browse('Latest'));
  assert.equal(input.mask(),modifierShift | modifierCtrl);
  assert.equal(input.locked,modifierShift);
  assert.equal(input.draft,'保留');
  assert.equal(input.start,1);
  input.screenMode(true);
  assert(!input.paging);
  input.paging = true;
  input.screenMode(false);
  assert(!input.browse('PgUp'));
  input.setReading(false);
  assert(!input.browse('PgDn'));
  assert.deepEqual(sent,['PgUp','PgDn','End:4']);
});

test('a terminal tap reopens the phone IME without sending a draft or consuming modifiers', () => {
  const {input, sent} = fixture();
  input.setDraft('保留草稿', 2);
  input.toggle('Ctrl', 100);
  input.setReading(true);
  assert(!input.tapToType(false, false, false));
  assert(!input.tapToType(true, true, true));
  input.paging = true;
  assert(!input.tapToType(true, true, false));
  assert(input.reading && input.paging);
  input.paging = false;
  assert(input.tapToType(false, true, false));
  assert(!input.reading && !input.pc);
  assert.equal(input.draft, '保留草稿');
  assert.equal(input.start, 2);
  assert.equal(input.mask(), modifierCtrl);
  input.pc = true;
  assert(!input.tapToType(true, true, false));
  input.setReading(true);
  assert(input.tapToType(true, false, false));
  assert(!input.pc);
  input.screenMode(true);
  input.setReading(true);
  assert(input.tapToType(true, true, false));
  assert(input.live && !input.reading);
  assert.deepEqual(sent, []);
});

test('long presses, selection drags and cancelled touches do not open an editor', () => {
  const gesture = new TerminalGesture();
  gesture.start(100, 36, 20);
  assert(gesture.finish(104, 32, 200));
  gesture.start(100, 36, 20);
  assert(!gesture.finish(100, 36, 380));
  gesture.start(100, 36, 20);
  gesture.move(100, 50, 20);
  assert(!gesture.finish(100, 36, 100));
  gesture.start(100, 36, 20);
  gesture.cancel();
  assert(!gesture.finish(100, 36, 40));
});

test('landscape reserves terminal height beside a keyboard that fits eight rows', () => {
  assert(!useSideKeyboard(414, 720));
  assert(!useSideKeyboard(384, 310));
  assert(!useSideKeyboard(820, 780));
  for (const height of [220, 262, 301, 340, 470]) {
    assert(useSideKeyboard(780, height));
    assert(sideKeyHeight(height) * 8 + 31 <= height);
  }
});

test('viewport and touch gestures use the same grid; scrolling never ends as an edit', () => {
  assert.deepEqual(terminalGrid(384,420,8.5,21),{cols:45,rows:20});
  assert.equal(terminalGrid(384,735,8.5,21).rows,35);
  assert.equal(terminalGrid(678,310,8.5,21).cols,79);
  const gesture = new TerminalGesture();
  gesture.start(25,65);
  assert.equal(gesture.move(25,14,21),2);
  assert.equal(gesture.move(25,8,21),0);
  assert(!gesture.finish(25,8));
  gesture.start(54,47);
  assert(gesture.finish(54,47));
  gesture.start(0,0);
  gesture.cancel();
  assert(!gesture.finish(0,0));
  gesture.start(50,50);
  assert.equal(gesture.move(122,40,20),0);
  assert.equal(gesture.move(132,10,20),0);
  assert(!gesture.finish(132,10));
  gesture.start(180,100);
  assert.equal(gesture.move(173,270,105),-1);
  assert.equal(gesture.move(173,70,105),1);
  assert(!gesture.finish(173,70));
  assert.equal(terminalText([{text:'中',row:0},{text:'文',row:0},{text:'X',row:2}],3),'中文\n\nX\n');
});
