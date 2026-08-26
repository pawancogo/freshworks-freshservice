/**
* Component: UiComponentsViewMoreComponent
*
* FOR: slack:@preethi-sathiyanarayanan

* Description:
*   Component for 'view more' view less' functionality
*   Accepts both html and text.
*   For text ellipsis please use ember-line-clamp addon
*
* Options :
*    1. maxHeight = default => '200' (px)
*    2. viewMoreText = default => 'fs.common.view_more'
*    3. viewLessText = default => 'fs.common.view_less'
*		 4. keepContentOpened = force expand the desc through parent
*		 5. scrollable = boolean value if content needs to be scrolled after certain height(scrollContainerMaxHeight)
*		 6. scrollContainerMaxHeight = cut off height when scroll should appear
*
* Features :
*   1. onOpen, onClose :- Callbacks event listeners for when collapsed & expanded
*
*/

import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { htmlSafe } from '@ember/template';
import { action} from '@ember/object';
import { inject as service } from '@ember/service';

const VM_CONTAINER_STYLES = 'overflow-y: hidden;';
const VM_CONTAINER_STYLES_WITH_SCROLL =(scrollContainerMaxHeight) => `overflow-y: auto; max-height:${scrollContainerMaxHeight ? scrollContainerMaxHeight+'px' : 'none'};`;
const DEFAULT_HEIGHT = '210';
export default class UiComponentsViewMoreComponent extends Component {
	@service intl;

	@tracked isOpen = false;
	@tracked needViewMore = false;

	maxHeight = this.args.maxHeight || DEFAULT_HEIGHT;
	viewMoreText = this.args.viewMoreText || this.intl.t('fs.common.view_more');
	viewLessText = this.args.viewLessText || this.intl.t('fs.common.view_less');

	get toggleText(){
		return this.isContentOpen ? this.viewLessText : this.viewMoreText;
	}

	get bodyStyle(){
		let styles = VM_CONTAINER_STYLES;
		if (!this.isContentOpen && this.needViewMore) {
			styles += ' max-height: ' + this.maxHeight + 'px;';
		}
		if(this.isContentOpen && this.args.scrollable){
			styles = VM_CONTAINER_STYLES_WITH_SCROLL(this.args.scrollContainerMaxHeight)
		}
		return htmlSafe(styles);
	}

	get isContentOpen() {
		return (this.isOpen || this.args.keepContentOpened);
	}

	get hideViewMore() {
		return this.args.hideViewMore || false;
	}

	@action
	calculateHeight( element ){
		this.needViewMore = element.getBoundingClientRect().height >= this.maxHeight;
    this.isOpen = false;
    this.toggleText;
	}

	@action
	toggle() {
		this.isOpen = !this.isContentOpen;

		//Callback Listeners
		if (this.isOpen) {
			let targetElem = document.querySelector('.view-more-component .view-more-body');
			targetElem.focus();
			this.args.onOpen?.();
		} else {
			this.args.onClose?.();
		}
	}

}
