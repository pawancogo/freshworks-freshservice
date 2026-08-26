import Component from '@glimmer/component';
import { tagName } from '@ember-decorators/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

@tagName('')
export default class WidgetCustomComponent extends Component {
  @service intl;

  get isFreshvisualWidget() {
    return ['avg_first_response', 'avg_resolution', 'sla'].includes(this.args.widget.typeName);
  }

  get errorLabel() {
    let widgetError = this.args.widget.widgetData.error;
    let widgetLabel = this.args.widget.configData.label;

    if(widgetError === 'widget_inaccessible') {
      return `${widgetLabel} ${this.intl.t('fs.dashboard.widget_error.feature_unavailable')}`
    }
    else {
      return `${widgetLabel} ${this.intl.t('fs.dashboard.widget_error.widget_filter')}`
    }
  }

  @action
  onHeaderClick() {
    this.args.onHeaderClick && this.args.onHeaderClick(...arguments);
  }
}