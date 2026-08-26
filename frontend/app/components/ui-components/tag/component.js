import Component from '@glimmer/component';

const SIZES = {
	THIN: 'thin'
};

const COLORS = {
	ORANGE: 'orange'
};

export default class TestPeriodAlertComponent extends Component {
	/** Text content of tag */
	text = this.args.text || '';

	/**
	 * To quickly build different css patterns and reuse.
	 * When the same tag with different css is needed, add a variant here and write css in it
	 */
	get size() {
		return SIZES[this.args.size?.toLowerCase()] || SIZES.THIN;
	}

	/**
	 * Supported bgcolor & corresponding text colors
	 */
	get color() {
		return COLORS[this.args.color?.toLowerCase()] || COLORS.ORANGE;
	}
}
