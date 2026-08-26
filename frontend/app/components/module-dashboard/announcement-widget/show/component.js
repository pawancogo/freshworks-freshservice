import Component from '@glimmer/component';
import { and } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { action } from "@ember/object";
import { inject as service } from '@ember/service';

export default class AnnouncementWidgetShow extends Component {
    @service dateTimeFormats;
		@service currentAccount;

    @and('announcement.visibleFrom', 'announcement.visibleTill') isScheduledBetween;

    get announcement() {
        return this.args.announcement;
    }

    get translationText() {
        return this.isScheduledBetween ? 'scheduled_between' : 'scheduled_from';
    }

    get dateFormat() {
        return this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
    }

		get visibilityLabel(){
			let visibility = this.announcement.visibility;

			if(visibility==='agents_only' || visibility==="requesters_only"){
				return `servicebot_${visibility}`;
			}

			return `esm_${visibility}`;
		}

    constructor() {
        super(...arguments);

        this.saveMarkAsRead.perform();
    }

    @(task(function*() {
        if(this.announcement && !this.announcement.isRead) {
            yield this.announcement.markAsRead();
            this.announcement.set('isRead', true);
        }
    }).restartable()) saveMarkAsRead;

    @action
    didUpdateContent() {
        this.saveMarkAsRead.perform();
    }
}
