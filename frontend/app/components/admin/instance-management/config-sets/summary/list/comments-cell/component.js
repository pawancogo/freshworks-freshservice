import Component from '@glimmer/component';
import { reads } from 'macro-decorators';

export default class InstanceManagementConfigSetsSummaryListCommentsCellComponent extends Component {
	@reads('args.row') row;

	// Format validation message for tooltip - split by '-\n-' separator and join with line breaks
	get tooltipValidationMessage() {
		return this.row.validationMessage.replace(/-\n-/g, '<br/>');
	}

	// Format validation message for plain content - remove separators
	get validationMessage() {
		return this.row.validationMessage.replace(/-\n-/g, ' ');
	}
}

