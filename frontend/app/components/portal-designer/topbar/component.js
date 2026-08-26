import Component from '@glimmer/component';
import TimeUtil from 'freshservice/utils/time-util';
import { inject as service } from '@ember/service';
export default class TopbarComponent extends Component {
	@service moment;
	@service intl;
	@service('portal-builder') builder;

	get updatedWhen() {
		let time_ago = TimeUtil.getRelativeDateFromNow(this.builder.currentModel.updated_at, this.moment);
		let key = this.builder.currentModel.draft ? 'updated_on' : 'published_on'
		return this.intl.t(`portal_designer.${key}`, {
			time_ago: time_ago
		})
	}
}
