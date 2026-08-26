import Component from '@glimmer/component';
import { typeOf } from '@ember/utils';

export default class DynamicFormForFieldHintComponent extends Component {
    get tooltipPosition() {
			let tooltipPositionFromParentComponent = this.hint.tooltipOptions?.position;
			let tooltipPos = tooltipPositionFromParentComponent || 'bottom';
			return tooltipPos;
    }

		get hint() {
			return typeOf(this.args.hint) === 'string' ? {helpText: this.args.hint} : (this.args.hint || {});
		}

		// Passing wormholeSelector will wormhole the hint
		get _wormholeSelector() {
			return this.hint.wormholeSelector;
		}

		get wormholeElement() {
			if (this._wormholeSelector) return document.querySelector(`${this._wormholeSelector} .form-field--label`);

			return null;
		}

		get hasWormholeElement() {
			return this._wormholeSelector && this.wormholeElement;
		}

		get popperContainer() {
			let defaultValue = false;
			let popperContainer = this.hint.tooltipOptions?.popperContainer;
			return popperContainer ? (document.querySelector(popperContainer) || defaultValue) : defaultValue;
		}
}
