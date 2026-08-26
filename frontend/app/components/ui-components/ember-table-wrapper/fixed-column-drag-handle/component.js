import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { guidFor } from '@ember/object/internals';
import { run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

const tooltipWidth = 420; // 420px - approx max width of the drag handle tooltip

export default class FixedColumnDragHandleComponent extends Component {
	id = guidFor(this);

	@service currentUser;
	@reads('currentUser.isRtl') isRtl;

	// Force the tooltip to re-render based on the newly updated `side` attribute
	@tracked forceUpdate = false;

	// Preferred initial direction
	@tracked side = this.isRtl ? 'left' : 'right';

	constructor() {
		super(...arguments);

		const setDirection = () => {
			const browserWidth = window.innerWidth;
			const tooltipEl = document.getElementById(this.id);
			const tableWidth = tooltipEl?.closest('.ember-table')?.offsetWidth || 0;
			const { left=0, right=0 } = tooltipEl?.parentElement?.getBoundingClientRect() || {};

			if (this.isRtl) {
				let remainingWidth = tableWidth - (browserWidth - left);
				if (remainingWidth < tooltipWidth) {
					this.side = 'right';
					this.forceUpdate = true;
				}
			} else {
				let remainingWidth = tableWidth - right;
				if (remainingWidth < tooltipWidth) {
					this.side = 'left';
					this.forceUpdate = true;
				}
			}
		};

		run.scheduleOnce('afterRender', this, setDirection);
	}
}
