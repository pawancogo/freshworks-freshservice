import { create, triggerable, text, isVisible} from 'ember-cli-page-object';

export default create({
  hoverSubjectCell: triggerable('mouseenter', '.subject-cell'),
  hoverAwaySubjectCell: triggerable('mouseleave', '.subject-cell'),
	subjectPopover: {
		scope: '.ember-popover.alert-subject-card-content',
		isVisible: isVisible(),
		isHidden: {
			isDescriptor: true,
			get() {
				// Get the computed style of the element
				const element = document.querySelector(this.scope);
				let style = window.getComputedStyle(element);
				// Check if the visibility property is 'hidden'
				return style.visibility === 'hidden';
			}
		},
	},
	description: {
		scope: '.description-text',
		isVisible: isVisible(),
		isNoDescriptionVisible: isVisible('.nodesc'),
	},
  integrationName: text('.requester-name'),
  createdTime: text('.subject-name-time-info  p'),
	isAlertSuppressedIconVisible: isVisible('.alert-suppressed-icon'),
});
