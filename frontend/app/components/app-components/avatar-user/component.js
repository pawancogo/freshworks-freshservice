import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { capitalize } from '@ember/string';
import { bool } from 'macro-decorators';
// import { match } from 'macro-decorators';

import { isPresent } from '@ember/utils';
import hashCode from 'freshservice/utils/hash-code';

const TOTAL_COLORS = 5;
const DEFAULT_SIZE = 'small';
const DEFAULT_URL = '/a/assets/images/profile_blank.gif';

const User = { name: 'Support' };

export default class AppComponentsAvatarUserComponentComponent extends Component {
	size = this.args.size || DEFAULT_SIZE;
	isCircle = isPresent(this.args.isCircle) ? this.args.isCircle : true;
	isTwoLetter = this.args.isTwoLetter || false;

	sizeClass = `avatar__icon avatar__icon--${this.size}`;
	circleClass = this.isCircle ? 'avatar__icon--circle' : '';
	classNames = `${this.sizeClass} ${this.circleClass}`;

	@service('profile-avatar') avatarService;

	@bool('imageUrl') hasAvatar;
	@bool('letterAvatar') hasLetter;
	// @match('size', /huge/) isLarge;

	get name () {
		return this.args.name || null;
	}

	get user () {
		return this.args.user || {};
	}

	get altTextName() {
		return this.name || this.user.name || "";
	}

	get imageSrc() {
		return this.args.imageUrl || DEFAULT_URL;
	}

	get imageUrl() {
		// return this.isLarge ? (this.user?.avatar?.attachment_url || '') : (this.user?.avatar?.thumb_url || '');
		return this.args.imageUrl;
	}

	get letterAvatar() {
		// non english char's will return false resulting in rendering default image
		let initials = this.name ? this.name.trim() : User.name; // get(this, 'user.name') Need to change it dynamically

		let letters = initials.split(' ').filter((elem) => {
			return isPresent(elem);
		});

		if (letters.length > 1 && this.isTwoLetter) {
			let first = capitalize(letters.shift()[0]);
			let last = capitalize(letters.shift()[0]);
			initials = first + last;
		} else {
			initials = capitalize(letters.shift()[0]);
		}

		if (/[a-z]/gi.test(initials)) {
			return initials;
		}
		return false;
	}

	get letterAvatarBg() {
		let code = hashCode(this.name || User.name);
		let colorCode = this.args.colorCount ? Math.abs(code % this.args.colorCount) : '';
		let avatarClass = this.args.avatarClass ? this.args.avatarClass+colorCode : '';
		return `avatar__initial avatar__initial--bg--${(code % TOTAL_COLORS) + 1} ${avatarClass}`;
	}

	constructor() {
		super(...arguments);
		this.avatarError = this._avatarError.bind(this);
	}

	async _avatarError(event) {

		// Added as _avatar error can get called even after component is destroyed if the image load takes time as this is callback for onerror event
		if(this.isDestroyed) {
			return;
		}

		let image = event.currentTarget;

		image.onerror = function () {
			this.src = DEFAULT_URL;	// fallback incase the `updatedUrl` is also failing for some reason
		};
		image.src = DEFAULT_URL;

		// Try re-fetch if user id exists
		if (this.user?.id) {
			const updatedUrl = await this.avatarService
				.getAvatarUrl(this.user.id)
				.then(({ image_url = '' }) => image_url);

			if (updatedUrl) {
				image.src = updatedUrl;
			}
			this.args.onAvatarUrlRefetch?.(image.src);
		}

		return true;
	}
}
