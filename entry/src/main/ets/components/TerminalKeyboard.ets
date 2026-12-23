// SPDX-License-Identifier: GPL-2.0-only
import { vibrator } from '@kit.SensorServiceKit';
import { TerminalKeyFace } from './TerminalKeyFace';
import { AppPalette, makePalette } from '../theme/Appearance';
import { keyboardRows, keyWeight, modifierBit, modifierShift, shiftedKey } from '../input/TerminalInput';
import { defaultShortcuts, functionKeys, shortcutRows, shortcutList, shortcutLabel, shortcutsPerRow, shortcutWidth,
  keyHeight, keyFont } from '../input/TerminalShortcuts';

const keyboardGutter = 6;
const arrows = ['Left', 'Up', 'Down', 'Right'];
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
  @StorageLink('terminalKeySize') keySize: number = 1;
  @Prop @Watch('cancelHold') shortcuts: string = defaultShortcuts;
  @Prop @Watch('cancelHold') pc: boolean = false;
  @Prop @Watch('cancelHold') reading: boolean = false;
  @Prop @Watch('cancelHold') paging: boolean = false;
  @Prop @Watch('cancelHold') live: boolean = false;
  @Prop @Watch('cancelHold') full: boolean = false;
  @Prop symbols: boolean = false;
  @Prop modifiers: number = 0;
  @Prop locked: number = 0;
  @Prop @Watch('cancelHold') disabled: boolean = false;
  @Prop @Watch('cancelHold') keyboardWidth: number = 0;
  @Prop compact: boolean = false;
  @Prop sideSize: number = 0;
  action: (name: string) => void = () => {};
  private softSupported?: boolean;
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

  private feedback(): void {
    try {
      const effect = vibrator.HapticFeedback.EFFECT_SOFT;
      if (this.softSupported === undefined) this.softSupported = vibrator.isSupportEffectSync(effect);
      const pulse: vibrator.VibrateEffect = this.softSupported ?
        { type: 'preset', effectId: effect, count: 1 } : { type: 'time', duration: 8 };
      vibrator.startVibration(pulse, { usage: 'touch' }).catch(() => {});
    } catch (_) {
      // Devices without a vibrator must still accept the key.
    }
  }

  private hold(name: string, event: TouchEvent): void {
    if (!repeating.includes(name)) return;
    if (event.type === TouchType.Down && !this.disabled && (!this.reading || this.paging)) {
      this.cancelHold();
      this.repeated = '';
      this.delay = setTimeout(() => {
        if (this.disabled || (this.reading && !this.paging)) return;
        this.repeated = name;
        this.feedback();
        this.repeat = setInterval(() => this.action(name), this.paging ? 320 : 90);
        this.action(name);
      }, 420);
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.cancelHold();
    }
  }

  private tap(name: string): void {
    this.cancelHold();
    if (this.repeated !== name && !this.disabled && (!this.reading || this.paging)) {
      this.feedback();
      this.action(name);
    }
    this.repeated = '';
  }

  private selected(name: string): boolean {
    return (this.modifiers & modifierBit(name)) !== 0 ||
      (name === 'Switch' && this.pc) || (name === 'Mode' && this.live);
  }

  private label(name: string): string {
    if (name === 'Switch') return this.pc ? '系统' : '虚拟';
    if (name === 'Mode') return this.live ? '实时' : '行输入';
    if (name === 'Space') return '空格';
    if (name.length === 1 && (this.modifiers & modifierShift)) return shiftedKey(name);
    return shortcutLabel(name);
  }

  private fontFor(name: string, virtual: boolean): number {
    const base = keyFont(this.keySize);
    if (!virtual) return base;
    if (!this.full) return base + (name.length === 1 ? 4 : 1);
    if (name === 'Esc' || name === 'Del' || functionKeys.includes(name)) return base - 1;
    return name.length === 1 ? base + 3 : base;
  }

  private buttonHeight(): number {
    const height = keyHeight(this.keySize);
    if (this.sideSize) return Math.min(height, this.sideSize);
    return this.compact && this.pc ? height - 6 : height;
  }

  @Builder
  keyButton(name: string, virtual: boolean) {
    Button({ type: ButtonType.Normal, stateEffect: false }) {
      TerminalKeyFace({ label: this.label(name), keyboardSwitch: name === 'Switch', virtual: virtual,
        locked: !!(modifierBit(name) & this.locked), selected: this.selected(name),
        font: this.fontFor(name, virtual),
        faceHeight: this.buttonHeight() - (this.sideSize ? 4 : 8) })
    }.id(virtual ? 'terminal-pc-' + name : keyId(name))
      .accessibilityText((name === 'Switch' ? '切换到' + this.label(name) + '键盘' :
        name === 'Enter' ? '回车' : this.label(name)) + ((modifierBit(name) & this.locked) ? '已锁定' : ''))
      .accessibilitySelected(this.selected(name)).focusOnTouch(false)
      .padding({ left: 2, right: 2 }).backgroundColor(Color.Transparent)
      .height(this.buttonHeight()).layoutWeight(keyWeight(name, virtual && this.full))
      .onTouch((event: TouchEvent) => this.hold(name, event)).onClick(() => this.tap(name))
  }

  @Builder
  controlMenu() {
    Menu() {
      ForEach(['Ctrl+A', 'Ctrl+D', 'Ctrl+E', 'Ctrl+L', 'Ctrl+Z', 'Esc'], (key: string) => {
        MenuItem({ content: key }).onClick(() => this.action(key))
      }, (key: string) => key)
    }
  }

  @Builder
  keyRow(names: string[], virtual: boolean) {
    Row() {
      ForEach(names, (name: string) => {
        if (name === 'Ctrl') {
          Row() {
            this.keyButton(name, virtual)
          }.layoutWeight(keyWeight(name, virtual && this.full)).bindContextMenu(this.controlMenu, ResponseType.LongPress)
        } else {
          this.keyButton(name, virtual)
        }
      }, (name: string) => name)
      if (!virtual && names.length < shortcutsPerRow) {
        Blank().layoutWeight(shortcutsPerRow - names.length)
      }
    }.width('100%').constraintSize({ maxWidth: virtual ? (this.full ? 900 : 560) :
      shortcutWidth * Math.max(shortcutsPerRow, names.length) })
      .justifyContent(FlexAlign.Center)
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
    Column() {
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
        Column() {
          ForEach(shortcutRows(shortcutList(this.shortcuts), this.keyboardWidth - 2 * keyboardGutter), (row: string[]) => {
            this.keyRow(row, false)
          }, (row: string[]) => row.join(' '))
        }.width('100%').padding({ left: keyboardGutter, right: keyboardGutter })
          .backgroundColor('#14' + this.palette.selected.substring(1))
        if (this.pc) {
          Column() {
            ForEach(keyboardRows(this.symbols, this.full, shortcutList(this.shortcuts)), (row: string[]) => {
              this.keyRow(row, true)
            }, (row: string[]) => row.join(' '))
          }.width('100%').padding({ left: keyboardGutter, right: keyboardGutter })
            .backgroundColor(this.palette.background)
        }
      }
    }.width('100%').padding({ left: this.reading ? keyboardGutter : 0, right: this.reading ? keyboardGutter : 0 })
      .backgroundColor(this.reading ? this.palette.background : Color.Transparent)
      .enabled(!this.disabled || this.reading)
  }
}
