import Component from '@glimmer/component';

export default class WidgetTitleComponent extends Component {
  titleSpanClassName = 'widget--title-content ';


  get titleClass() {
    return this.titleSpanClassName;
  }

  get label() {
    return this.args.label;
  }

  get renderPrimaryIcon() {
    return this.args.showPrimaryIcon || false
  }

  get visibleLabel() {
    return this.label;
  }
}