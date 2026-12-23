// SPDX-License-Identifier: GPL-2.0-only
import { AppPalette, makePalette } from '../theme/Appearance';
import { keyboardRows, modifierBit, modifierShift, shiftedKey } from '../input/TerminalInput';

const arrows = ['Left', 'Up', 'Down', 'Right'];
const arrowLabels = ['←', '↑', '↓', '→'];
const repeating = ['Left', 'Right', 'Up', 'Down', 'Backspace', 'Del', 'PgUp', 'PgDn'];

function keyId(name: string): string {
  if (name === 'Ctrl') return 'uml-control-keys';
  if (name === 'Ctrl+C') return 'uml-interrupt';
  if (name === 'Tab') return 'uml-shortcut-0';
  if (arrows.includes(name)) return 'uml-shortcut-' + (arrows.indexOf(name) + 1);
  if (name === 'Enter') return 'uml-send';
  return 'terminal-key-' + name;
}

@Component
export struct TerminalKeyboard {
  @StorageLink('appPalette') palette: AppPalette = makePalette('blue', true);
  @Prop @Watch('cancelHold') pc: boolean = false;
  @Prop @Watch('cancelHold') reading: boolean = false;
  @Prop @Watch('cancelHold') paging: boolean = false;
  @Prop @Watch('cancelHold') live: boolean = false;
  @Prop fn: boolean = false;
  @Prop symbols: boolean = false;
  @Prop modifiers: number = 0;
  @Prop locked: number = 0;
  @Prop @Watch('cancelHold') disabled: boolean = false;
  @Prop compact: boolean = false;
  @Prop sideSize: number = 0;
  action: (name: string) => void = () => {};
  private delay: number = -1;
  private repeat: number = -1;
  private repeated: string = '';

  aboutToDisappear(): void {
    this.cancelHold();
  }

  private cancelHold(): void {
    if (this.delay >= 0) clearTimeout(this.delay);
    if (this.repeat >= 0) clearInterval(this.repeat);
    this.delay = -1;
    this.repeat = -1;
  }

  private hold(name: string, event: TouchEvent): void {
    if (!repeating.includes(name)) return;
    if (event.type === TouchType.Down && !this.disabled && (!this.reading || this.paging)) {
      this.cancelHold();
      this.repeated = '';
      this.delay = setTimeout(() => {
        if (this.disabled || (this.reading && !this.paging)) return;
        this.repeated = name;
        this.repeat = setInterval(() => this.action(name), this.paging ? 320 : 90);
        this.action(name);
      }, 420);
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.cancelHold();
    }
  }

  private tap(name: string): void {
    this.cancelHold();
    if (this.repeated !== name && !this.disabled && (!this.reading || this.paging)) this.action(name);
    this.repeated = '';
  }

  private selected(name: string): boolean {
    return (this.modifiers & modifierBit(name)) !== 0 || (name === 'Fn' && this.fn);
  }

  private keyBackground(name: string, pcRow: number): string {
    if ((modifierBit(name) & this.locked) || (pcRow >= 0 && name === 'Enter')) return this.palette.accent;
    if (this.selected(name) || name === 'Switch' || (name === 'Mode' && this.live)) return this.palette.selected;
    return pcRow > 0 && (name.length === 1 || name === 'Space') ? this.palette.raised : this.palette.surface;
  }

  private foreground(name: string, pcRow: number): string {
    if ((modifierBit(name) & this.locked) || (pcRow >= 0 && name === 'Enter')) return this.palette.onAccent;
    if (this.selected(name) || name === 'Switch' || (name === 'Mode' && this.live)) return this.palette.selectedText;
    if (name === 'Esc') return this.palette.warning;
    return name === 'Hide' || name === 'Fn' ? this.palette.accent : this.palette.foreground;
  }

  private label(name: string): string {
    if (arrows.includes(name)) return arrowLabels[arrows.indexOf(name)];
    if (name === 'Switch') return this.pc ? '手机' : '电脑';
    if (name === 'Hide') return '收起';
    if (name === 'Mode') return this.live ? '实时' : '行输入';
    if (name === 'Backspace') return '⌫';
    if (name === 'Space') return '空格';
    if (name === 'Enter') return '↵';
    if (name.length === 1 && (this.modifiers & modifierShift)) return shiftedKey(name);
    return name;
  }

  private weight(name: string): number {
    if (name === 'Space') return 3.2;
    if (name === 'Enter' || name === 'Backspace' || name === 'Ctrl+C') return 1.4;
    if (name === 'Mode' || name === 'Switch' || name === 'Hide') return 1.34;
    if (modifierBit(name)) return 1.12;
    return 1;
  }

  @Builder
  keyButton(name: string, pcRow: number = -1) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 2 }) {
        if (modifierBit(name) & this.locked) {
          SymbolGlyph($r('sys.symbol.lock_fill')).fontSize(12).fontColor([this.palette.onAccent])
        } else if (name === 'Switch') {
          SymbolGlyph($r('sys.symbol.keyboard')).fontSize(15).fontColor([this.palette.selectedText])
        } else if (name === 'Hide') {
          SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(12).fontColor([this.palette.accent])
        }
        Text(this.label(name)).fontFamily('sans-serif').fontWeight(FontWeight.Medium)
          .fontSize(name === 'Enter' || arrows.includes(name) || name === 'Backspace' ? 18 :
            (pcRow > 0 && name.length === 1 ? 17 : 13))
          .fontColor(this.foreground(name, pcRow)).maxLines(1).minFontSize(10).maxFontSize(
            name === 'Enter' || arrows.includes(name) || name === 'Backspace' ? 18 :
              (pcRow > 0 && name.length === 1 ? 17 : 13))
        if (modifierBit(name) & this.modifiers & ~this.locked) {
          Circle().width(5).height(5).fill(this.palette.accent)
        }
      }.justifyContent(FlexAlign.Center)
    }.id(pcRow < 0 ? keyId(name) : 'terminal-pc-' + name)
      .accessibilityText(this.label(name) + ((modifierBit(name) & this.locked) ? '已锁定' : ''))
      .accessibilitySelected(this.selected(name)).focusOnTouch(false).padding(0)
      .height(this.sideSize || (this.compact ? (pcRow < 1 ? 28 : 31) : (pcRow === 0 ? 34 : (pcRow < 0 ? 37 : 40))))
      .layoutWeight(this.weight(name)).backgroundColor(this.keyBackground(name, pcRow))
      .border({ width: this.selected(name) ? 1 : 0, color: this.palette.accent, radius: 8 })
      .onTouch((event: TouchEvent) => this.hold(name, event)).onClick(() => this.tap(name))
  }

  @Builder
  keyRow(names: string[], pcRow: number) {
    Row({ space: 4 }) {
      ForEach(names, (name: string) => {
        this.keyButton(name, pcRow)
      }, (name: string) => name)
    }.width('100%').padding({ left: pcRow === 3 ? '5%' : 0, right: pcRow === 3 ? '5%' : 0 })
  }

  @Builder
  browseButton(name: string, label: string, id: string) {
    Button(label, { type: ButtonType.Normal }).id(id)
      .height(36).layoutWeight(1).borderRadius(8).padding({ left: 2, right: 2 })
      .fontSize(14).labelStyle({ maxLines: 1, minFontSize: 11, maxFontSize: 14 })
      .fontColor(name === 'Show' ? this.palette.selectedText : this.palette.foreground)
      .backgroundColor(name === 'Show' ? this.palette.selected : this.palette.raised)
      .focusOnTouch(false).enabled(!this.disabled)
      .onTouch((event: TouchEvent) => this.hold(name, event))
      .onClick(() => this.tap(name))
  }

  build() {
    Column({ space: this.compact ? 3 : 6 }) {
      if (this.reading && this.paging) {
        Row({ space: 5 }) {
          this.browseButton('Select', '选字', 'terminal-select')
          this.browseButton('PgUp', '↑ 上页', 'terminal-page-up')
          this.browseButton('PgDn', '↓ 下页', 'terminal-page-down')
          this.browseButton('Latest', '最新', 'terminal-latest')
          this.browseButton('Show', '键盘', 'terminal-expand')
        }.width('100%')
      } else if (this.reading) {
        Row({ space: 5 }) {
          Button('↓ 回到光标', { type: ButtonType.Normal }).id('terminal-return')
            .fontSize(14).fontColor(this.palette.secondary).backgroundColor(Color.Transparent)
            .layoutWeight(1).padding(2).labelStyle({ maxLines: 1, minFontSize: 11, maxFontSize: 14 })
            .focusOnTouch(false).height(36).onClick(() => this.action('Cursor'))
          Button('滑动翻页', { type: ButtonType.Normal }).id('terminal-pager')
            .height(36).layoutWeight(1).borderRadius(9).padding(2)
            .fontSize(14).labelStyle({ maxLines: 1, minFontSize: 11, maxFontSize: 14 })
            .fontColor(this.palette.accent).backgroundColor(this.palette.raised)
            .focusOnTouch(false).enabled(!this.disabled).onClick(() => this.action('Pager'))
          Button({ type: ButtonType.Normal }) {
            Row({ space: 6 }) {
              SymbolGlyph($r('sys.symbol.keyboard')).fontSize(16).fontColor([this.palette.selectedText])
              Text('展开键盘').fontSize(14).fontColor(this.palette.selectedText)
            }
          }.id('terminal-expand').height(36).layoutWeight(1).padding(2).borderRadius(9)
            .focusOnTouch(false).backgroundColor(this.palette.selected).enabled(!this.disabled)
            .onClick(() => this.action('Show'))
        }.width('100%')
      } else {
        this.keyRow(['Esc', 'Ctrl', 'Alt', 'Shift', 'Tab', 'Switch', 'Hide'], -1)
        this.keyRow(['Ctrl+C', 'Left', 'Up', 'Down', 'Right', 'Enter', 'Mode'], -1)
        if (this.pc) {
          Divider().color(this.palette.border)
          ForEach(keyboardRows(this.symbols, this.fn), (keys: string[], row: number) => {
            this.keyRow(keys, row)
          }, (keys: string[], row: number) => row.toString() + keys.join(' '))
        }
      }
    }.width('100%').padding({ left: 6, right: 6, top: this.compact ? 3 : 6, bottom: this.compact ? 3 : 6 })
      .backgroundColor(this.palette.background).enabled(!this.disabled || this.reading)
  }
}
