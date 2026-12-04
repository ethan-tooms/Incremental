import Phaser from 'phaser';

/** Loads assets, then hands off to the game. Empty until we have real assets. */
export class BootScene extends Phaser.Scene {
  constructor() {
    super('Boot');
  }

  create(): void {
    this.scene.start('Game');
  }
}
