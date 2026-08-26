import Component from '@glimmer/component';

export default class UiComponentsStarRatingComponent extends Component {
    get readOnly() {
        return this.args.readOnly;
    }

    get totalStars() {
        return this.args.totalStars;
    }

    get starsGiven() {
        if(this.readOnly) {
            return this.args.starsGiven;
        }
        return null;
    }
}
