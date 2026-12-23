// SPDX-License-Identifier: GPL-2.0-only
import { AppPalette, makePalette } from '../theme/Appearance';

@Component
export struct SettingsButtonGroup {
  @StorageLink('appPalette') palette: AppPalette = makePalette('blue', true);
  title: string = '';
  idPrefix: string = '';
  labels: string[] = [];
  ids: string[] = [];
  @Prop current: number = 0;
  choose: (index: number) => void = () => {};

  build() {
    Column({ space: 16 }) {
      Text(this.title).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.palette.foreground)
      Row({ space: 8 }) {
        ForEach(this.labels, (label: string, index: number) => {
          Button(label, { type: ButtonType.Normal }).id(this.idPrefix + (this.ids[index] ?? index.toString()))
            .layoutWeight(1).height(42).borderRadius(10).fontSize(14)
            .fontWeight(this.current === index ? FontWeight.Bold : FontWeight.Medium)
            .backgroundColor(this.current === index ? this.palette.selected : this.palette.raised)
            .fontColor(this.current === index ? this.palette.selectedText : this.palette.secondary)
            .accessibilitySelected(this.current === index).onClick(() => this.choose(index))
        })
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
