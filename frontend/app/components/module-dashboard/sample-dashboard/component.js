import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
export default class SampleDashboard extends Component {

	@tracked showVideoDialog = false;

	previewVideoBtn = null;
	dismissBannerBtn = null;

	showVideoListener = () => {
		this.onClickShowVideo();
	}

	dismissBannerListener = () => {
		this.args.dismissBanner();
	}

	@action
	registerListener() {
		// These elements are from translation text.
		// Hence attached event after inserting into DOM
		this.previewVideoBtn = document.getElementById('preview_dashboard_video');
		this.previewVideoBtn?.addEventListener('click', this.showVideoListener);
		this.dismissBannerBtn = document.getElementById('dismiss_sample_db_banner');
		this.dismissBannerBtn?.addEventListener('click', this.dismissBannerListener);
	}

	@action
	onClickShowVideo() {
		this.showVideoDialog = true;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.previewVideoBtn?.removeEventListener('click', this.showVideoListener);
		this.dismissBannerBtn?.removeEventListener('click', this.dismissBannerListener);
	}

}
