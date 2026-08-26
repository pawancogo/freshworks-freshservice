import BasicDropdown from 'ember-basic-dropdown/components/basic-dropdown';
import classic from 'ember-classic-decorator';

const BOTTOM_OFFSET = 300;

@classic
export default class extends BasicDropdown {

	constructor() {
		super(...arguments);
	}

	reposition() {
		if(this.renderInPlace && !this.enforcePassedPosition) {
			let verticalPosition;
			let triggerElement = document.querySelector(`[data-ebd-id=${this.publicAPI.uniqueId}-trigger]`);

			if((window.innerHeight - triggerElement.getBoundingClientRect().top) < BOTTOM_OFFSET)
				verticalPosition = 'above';
			else
				verticalPosition = null;

			this.setProperties({
				vPosition: verticalPosition,
				verticalPosition: verticalPosition
			});
		}

		super.reposition();
	}
}
