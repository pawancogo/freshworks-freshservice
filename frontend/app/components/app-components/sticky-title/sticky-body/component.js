import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class AppComponentsStickyTitleStickyBodyComponent extends Component {
    @action
    attachScrollListener(elem) {
        const _target = this.args.scrollOnBody ? document : elem;
        _target.addEventListener('scroll', this.args.onScrollHandler);
    }

    @action
    detachScrollListener(elem) {
        const _target = this.args.scrollOnBody ? document : elem;
        _target.removeEventListener('scroll', this.args.onScrollHandler);
    }

    @action
    onStickyBodyInsert(elem) {
        this.attachScrollListener(elem);
        this.calculateParentAndOffsetCB(elem);
    }

    @action
    calculateParentAndOffsetCB(elem) {
        const _target = this.args.scrollOnBody ? document.body : elem;
        this.args.calculateParentAndOffset(_target);
    }
}
