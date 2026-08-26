import Component from '@glimmer/component';

export default class CustomPopup extends Component {

    get togglePopup() {
        return this.args.togglePopup || false;
    }

    get popupCustomStyle() {
        let {top, left, right, bottom} = this.args;
        let style = '';
        if(top) style+= `top: ${top}px;`;
        if(left) style+= `left: ${left}px;`;
        if(bottom) style+= `bottom: ${bottom}px;`;
        if(right) style+= `right: ${right}px;`;
        return style;
    }
}