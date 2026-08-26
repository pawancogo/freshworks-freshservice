import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task, timeout } from 'ember-concurrency';

const DEBOUNCE_DELAY = 200;
const STICKY_HEADER_HEIGHT = 18;

export default class AppComponentsStickyTitleComponent extends Component {
    stickyElemSelector = this.args.stickyElemSelector;
    stickyOffsetTop = this.args.stickyOffsetTop || 32;

    @tracked isStickyHeaderActive = this.args.isStickyHeaderActive || false;

    // TODO: doing DOM Manipulation as a temporary fix need to revisit this later
    @(task(function * () {
        if(this.parentElem.protoOverriddenCumulativeScrollOffset().top < this.stickyOffsetTop) {
            this.isStickyHeaderActive = false;
            this.stickyTarget.classList.remove("slide-up");
            this.stickyTarget.innerText = "";
            return;
        }
        yield timeout(DEBOUNCE_DELAY);
        let stickyElement = 
            Array.from(
                this.parentElem.querySelectorAll(this.stickyElemSelector)
            ).filter(ele => (ele.getBoundingClientRect().top + ele.getBoundingClientRect().height) < this.parentOffset).pop();
        if(stickyElement) {
            this.isStickyHeaderActive = true;
            this.stickyTarget.classList.add("slide-up");
            this.stickyTarget.innerText = stickyElement.innerText;
        }
    }).restartable()) setStickyElement;

    @action
    onScrollHandler() {
        if(this.args.scrollOnBody && !document.querySelector(this.args.stickOnlyIfSelector)) {
            // When scrollListener is added for body, it will be triggered for every other tabs scroll event
            // Stopping that by sending a unique selector, when not matched the sticky logic cb will be skipped
            return;
        }
        this.setStickyElement.perform();
    }

    @action
    calculateParentAndOffset(elem) {
        if(this.args.scrollOnBody) {
            elem = elem.querySelector(this.args.altParentElemSelector);
        }
        this.parentElem = elem;
        this.parentOffset = this.args.customParentOffsetTop || (elem.getBoundingClientRect().top + STICKY_HEADER_HEIGHT);
    }

    @action
    registerStickyTarget(elem) {
        this.stickyTarget = elem.querySelector(".sticky-header #sticky-title");
    }

}
