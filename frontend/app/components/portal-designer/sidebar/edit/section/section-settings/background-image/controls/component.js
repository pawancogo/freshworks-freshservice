import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import { BACKGROUND_SIZE_FIT_VALUE } from 'freshservice/constants/portal-designer';

export default class ControlsComponent extends Component {
	@service('portal-builder') builder;

	@tracked isCustomControlsShown = false;
	@tracked size = this.width;

	fitSizeValue = BACKGROUND_SIZE_FIT_VALUE;

	get width() {
		const width = this.args.backgroundSize.split(',')[0].split(' ')[0];

		if (width.endsWith('%'))
			return width.substring(0, width.indexOf('%'));
		else
			return '';
	}

	get positionX() {
		return this.getPosition('horizontal');
	}

	get positionY() {
		return this.getPosition('vertical');
	}

	@action
	updateCustomControlStates() {
		if (this.args.backgroundSize === this.fitSizeValue) {
			document.getElementById('radio-fit').checked = true;
			return;
		}

		document.getElementById('radio-custom').checked = true;
		this.isCustomControlsShown = true;
	}

	@action
	updateSize() {
		this.size = this.width;
	}

	@action
	onSizeRadioChange(event) {
		const backgroundSizeValue = event.target.value === 'custom' ? `${this.size}%` : this.fitSizeValue;

		if (backgroundSizeValue === this.fitSizeValue) {
			this.isCustomControlsShown = false;
		} else {
			this.isCustomControlsShown = true;
		}

		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionId,
			propertyName: 'background-size',
			value: backgroundSizeValue
		});

		this.builder.updateStyle({
			template: this.builder.templateName,
			elementId: this.builder.selectionId,
			propertyName: 'background-size',
			value: backgroundSizeValue
		});
	}

	@action
	onSizeInput(event) {
		this.size = event.target.value;

		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionId,
			propertyName: 'background-size',
			value: `${event.target.value}%`
		});
	}

	@action
	onSizeChange(event) {
		this.builder.updateStyle({
			template: this.builder.templateName,
			elementId: this.builder.selectionId,
			propertyName: 'background-size',
			value: `${event.target.value}%`
		});
	}

	@action
	onPositionXInput(event) {
		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionId,
			propertyName: 'background-position-x',
			value: `${event.target.value}%`
		});
	}

	@action
	onPositionXChange(event) {
		this.builder.updateStyle({
			template: this.builder.templateName,
			elementId: this.builder.selectionId,
			propertyName: 'background-position-x',
			value: `${event.target.value}%`
		});
	}

	@action
	onPositionYInput(event) {
		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionId,
			propertyName: 'background-position-y',
			value: `${event.target.value}%`
		});
	}

	@action
	onPositionYChange(event) {
		this.builder.updateStyle({
			template: this.builder.templateName,
			elementId: this.builder.selectionId,
			propertyName: 'background-position-y',
			value: `${event.target.value}%`
		});
	}

	getPosition(type) {
		let position;
		if (type === 'horizontal')
			position = this.args.backgroundPosition.split(',')[0].split(' ')[0];
		else
			position = this.args.backgroundPosition.split(',')[0].split(' ')[1];

		if (position && position.endsWith('%'))
			return position.substring(0, position.indexOf('%'));
		else
			return '0';
	}
}
