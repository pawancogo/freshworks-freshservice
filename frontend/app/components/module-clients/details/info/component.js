import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
export default class ClientDetailsSubjectComponent extends Component {
  @service moment;
  @service intl;
  @service dateTimeFormats;

  get model() {
    return this.args.model;
  }

  get reportedTimeMessage() {
    let absoluteDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(this.model.createdAt, this.moment, this.dateTimeFormats);
    let text = this.intl.t('fs.clients.created_on', {
      absoluteDate: absoluteDateText
    });
    return text;
  }

  get truncateSubject() {
    return this.subject && this.subject.length > 10;
  }
}
