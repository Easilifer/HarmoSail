// SPDX-License-Identifier: GPL-2.0-only
import { AppPalette, makePalette } from '../theme/Appearance';

@Component
export struct TerminalKeyFace {
  @StorageLink('appPalette') palette: AppPalette = makePalette('blue', true);
  @Prop label: string;
  @Prop faceHeight: number;
  @Prop font: number;
  @Prop keyboardSwitch: boolean = false;
  @Prop virtual: boolean = false;
  @Prop selected: boolean = false;
  @Prop locked: boolean = false;

  build() {
    Row({ space: 1 }) {
      if (this.keyboardSwitch) {
        SymbolGlyph($r('sys.symbol.keyboard')).fontSize(this.font + 5)
          .fontColor([this.selected ? this.palette.selectedText : this.palette.secondary])
        SymbolGlyph($r('sys.symbol.arrow_left_arrow_right')).fontSize(this.font)
          .fontColor([this.selected ? this.palette.selectedText : this.palette.secondary])
      } else {
        if (this.locked) {
          SymbolGlyph($r('sys.symbol.lock_fill')).fontSize(9).fontColor([this.palette.selectedText])
        }
        Text(this.label).fontWeight(FontWeight.Medium).maxLines(1)
          .fontSize(this.font).minFontSize(8).maxFontSize(this.font)
          .fontColor(this.selected ? this.palette.selectedText : this.palette.secondary)
      }
    }.justifyContent(FlexAlign.Center).width('100%').height(this.faceHeight)
      .borderRadius(6).backgroundColor(this.selected ? this.palette.selected :
        (this.virtual ? this.palette.raised : this.palette.surface))
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}
