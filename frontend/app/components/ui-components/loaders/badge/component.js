import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

export default class LoaderBadgeComponent extends Component {
	@service intl;
	@reads('args.message') message;
	@reads('args.imageSource') imageSource;

	get loaderMessage() {
		return this.message ? this.message : this.intl.t('fs.common.loading');
	}

	get imageSrc() {
		return this.imageSource
			? this.imageSource
			: '/a/assets/images/ellipsis-loader.svg';
	}
}
