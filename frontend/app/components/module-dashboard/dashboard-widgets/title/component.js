import Component from '@glimmer/component';
import { truncate } from 'ember-cli-string-helpers/helpers/truncate';

const TRUNCATE_THRESHOLD = 40;
const BREAK_THRESHOLD = 25;

export default class WidgetTitleComponent extends Component {
  titleSpanClassName = 'widget--title-content ';
  warningTitleClassName = 'widget--has-warning-msg';
  
  get isWarning() {
    let widgetData = this.args.widget.widgetData;
    return widgetData && widgetData.warning && !widgetData.error
  }

  get titleClampClass() {
    if(this.isWarning) {
      return null;
    }
    let ellipsisLen = (this.args.isEdit || this.args.widget.widgetCategory === 'approval') ? '2' : '3';
    return `ellipsis-clamp-${ellipsisLen}`;
  }

  get titleClass() {
    return this.titleSpanClassName + (this.isWarning ? this.warningTitleClassName : '');
  }

  get label() {
    return this.args.widget.configData.label;
  }

  get visibleLabel() {
    if(this.isWarning) {
      return truncate([this.args.widget.configData.label, TRUNCATE_THRESHOLD, true]);
    }

    return this.label;
  }

  get breakType() {
    return (this.label?.split(' ')[0]?.length > BREAK_THRESHOLD) && 'br-type-all';
  }

  get tooltipOptions() {
    return {
      allowHTML: false
    }
  }
}