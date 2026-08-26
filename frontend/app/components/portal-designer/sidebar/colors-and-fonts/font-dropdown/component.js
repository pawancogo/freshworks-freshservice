import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { FONTS } from 'freshservice/constants/portal-designer/fonts';
export default class FontDropdownComponent extends Component {
	fonts = FONTS;
	@tracked selected = this.args.selected;
	@action
	onChange(selected) {
		this.selected = selected;
		this.args.onChange(event, selected);
	}
}