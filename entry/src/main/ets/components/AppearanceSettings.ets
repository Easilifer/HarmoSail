// SPDX-License-Identifier: GPL-2.0-only
import { common } from '@kit.AbilityKit';
import { AppPalette, makePalette, applyAppearance } from '../theme/Appearance';

@Component
export struct AppearanceSettings {
  @StorageLink('terminalFontSize') fontSize: number = 14;
  @StorageLink('terminalSwipePages') swipePages: boolean = true;
  @StorageLink('appPalette') palette: AppPalette = makePalette('blue', true);
  @StorageLink('appearanceMode') mode: string = 'system';
  @StorageLink('appearanceAccent') accent: string = 'blue';

  private update(): void {
    applyAppearance(this.getUIContext().getHostContext() as common.UIAbilityContext);
  }

  @Builder
  modeButton(label: string, id: string) {
    Button(label, { type: ButtonType.Normal }).id('appearance-mode-' + id).layoutWeight(1).height(42)
      .borderRadius(10).fontSize(14).fontWeight(this.mode === id ? FontWeight.Bold : FontWeight.Medium)
      .backgroundColor(this.mode === id ? this.palette.selected : this.palette.raised)
      .fontColor(this.mode === id ? this.palette.selectedText : this.palette.secondary)
      .accessibilitySelected(this.mode === id).onClick(() => { this.mode = id; this.update(); })
  }

  @Builder
  accentButton(label: string, id: string) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 10 }) {
        Circle().width(22).height(22).fill(makePalette(id, this.palette.dark).accent)
        Text(label).fontSize(15).fontColor(this.palette.foreground)
        Blank()
        if (this.accent === id) { Text('✓').fontSize(18).fontColor(this.palette.accent) }
      }.width('100%').padding(14)
    }.id('appearance-accent-' + id).height(56).width('100%').padding(0).borderRadius(12)
      .backgroundColor(this.accent === id ? this.palette.selected : this.palette.raised)
      .accessibilityText(label).accessibilitySelected(this.accent === id)
      .onClick(() => { this.accent = id; this.update(); })
  }

  build() {
    Column({ space: 16 }) {
      Row({ space: 12 }) {
        Text('终端字号').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.palette.foreground)
        Blank()
        Button('−').id('terminal-font-smaller').width(42).height(36).fontSize(18).padding(0)
          .backgroundColor(this.palette.raised).fontColor(this.palette.foreground)
          .enabled(this.fontSize > 10).onClick(() => { this.fontSize--; })
        Button(this.fontSize.toString()).id('terminal-font-reset').width(46).height(36).fontSize(15)
          .padding(0).backgroundColor(this.palette.selected).fontColor(this.palette.selectedText)
          .accessibilityText('字号 ' + this.fontSize + '，点按重置').onClick(() => { this.fontSize = 14; })
        Button('+').id('terminal-font-larger').width(42).height(36).fontSize(18).padding(0)
          .backgroundColor(this.palette.raised).fontColor(this.palette.foreground)
          .enabled(this.fontSize < 24).onClick(() => { this.fontSize++; })
      }.width('100%')
      Row({ space: 12 }) {
        Column({ space: 4 }) {
          Text('全屏程序滑动翻页').fontSize(15).fontColor(this.palette.foreground)
          Text('实时输入时，滑动会向未启用鼠标的全屏程序发送 PgUp 或 PgDn。收起键盘后，可在底栏单独开启「滑动翻页」。')
            .fontSize(12).fontColor(this.palette.muted)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.swipePages }).id('terminal-page-swipes')
          .onChange((enabled: boolean) => { this.swipePages = enabled; })
      }.width('100%')
      Text('模式').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.palette.foreground)
      Row({ space: 8 }) {
        this.modeButton('跟随系统', 'system')
        this.modeButton('浅色', 'light')
        this.modeButton('深色', 'dark')
      }.width('100%')
      Text('配色').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.palette.foreground).margin({ top: 8 })
      Grid() {
        GridItem() { this.accentButton('绿', 'green') }
        GridItem() { this.accentButton('蓝', 'blue') }
        GridItem() { this.accentButton('紫', 'purple') }
        GridItem() { this.accentButton('石墨', 'graphite') }
      }.columnsTemplate('1fr 1fr').columnsGap(10).rowsGap(10).height(122)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
