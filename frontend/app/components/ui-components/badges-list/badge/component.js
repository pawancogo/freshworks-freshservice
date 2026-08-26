import Component from '@glimmer/component';

export default class BadgesListComponent extends Component {

	defaultBadgeType = 'white';

	get badgeType(){
		return this.args.badge.type || this.defaultBadgeType;
	}

	get badgeClasses() {
		const { badgeClass, size } = this.args.badge;

		// Start with the base classes
		let classes = `flex-center ember-badge ember-badge-${this.badgeType} `;
		// If badgeClass is defined, add it to the classes
		if (badgeClass) {
			classes += `${badgeClass} `;
		}
		if (size) {
			classes += `ember-badge-${size}`;
		}
		return classes;
	}
}
