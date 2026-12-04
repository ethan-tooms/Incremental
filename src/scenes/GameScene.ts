import Phaser from 'phaser';
import { COLORS, GAME_HEIGHT, GAME_WIDTH } from '../config';
import { formatNumber } from '../core/format';

/** Bucket 1 placeholder: proves rendering, scaling, text and the game loop work. */
export class GameScene extends Phaser.Scene {
  private fpsText!: Phaser.GameObjects.Text;
  private ticker!: Phaser.GameObjects.Text;
  private elapsed = 0;

  constructor() {
    super('Game');
  }

  create(): void {
    this.add.rectangle(GAME_WIDTH / 2, GAME_HEIGHT / 2, GAME_WIDTH, GAME_HEIGHT, COLORS.soil);
    this.add.rectangle(GAME_WIDTH / 2, GAME_HEIGHT - 60, GAME_WIDTH, 120, COLORS.soilDark);

    // Placeholder compost bin.
    this.add.rectangle(GAME_WIDTH / 2, GAME_HEIGHT / 2 + 60, 140, 110, COLORS.bin).setStrokeStyle(4, 0x4a3220);

    // A few drifting "leaves" to prove the update loop runs.
    for (let i = 0; i < 12; i++) {
      const leaf = this.add.ellipse(
        Phaser.Math.Between(40, GAME_WIDTH - 40),
        Phaser.Math.Between(-200, GAME_HEIGHT - 200),
        18,
        10,
        COLORS.leaf,
      );
      this.tweens.add({
        targets: leaf,
        y: GAME_HEIGHT - 130,
        x: leaf.x + Phaser.Math.Between(-60, 60),
        angle: Phaser.Math.Between(-180, 180),
        duration: Phaser.Math.Between(3000, 6000),
        repeat: -1,
        delay: Phaser.Math.Between(0, 3000),
      });
    }

    this.add
      .text(GAME_WIDTH / 2, 140, 'COMPOST', { fontFamily: 'monospace', fontSize: '72px', color: COLORS.text })
      .setOrigin(0.5);
    this.add
      .text(GAME_WIDTH / 2, 210, 'Bucket 1 — engine running', {
        fontFamily: 'monospace',
        fontSize: '22px',
        color: COLORS.textDim,
      })
      .setOrigin(0.5);

    this.ticker = this.add
      .text(GAME_WIDTH / 2, GAME_HEIGHT / 2 + 160, '', { fontFamily: 'monospace', fontSize: '24px', color: COLORS.text })
      .setOrigin(0.5);
    this.fpsText = this.add.text(12, 10, '', { fontFamily: 'monospace', fontSize: '16px', color: COLORS.textDim });
  }

  update(_time: number, delta: number): void {
    // Exponential "fake soil" counter to show big-number formatting.
    this.elapsed += delta / 1000;
    const soil = Math.pow(10, this.elapsed / 2);
    this.ticker.setText(`Soil: ${formatNumber(soil)}`);
    this.fpsText.setText(`FPS ${Math.round(this.game.loop.actualFps)}`);
  }
}
