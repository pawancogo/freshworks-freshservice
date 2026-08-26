import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

import { ABANDONED_CALL_TYPE, PHONE_CALL_TYPES } from 'freshservice/constants/tickets/phone-call-details';

export default class AppComponentsPhoneCallDetailsComponent extends Component {
    @service intl;
    minuteInSeconds = 60

    get phoneCallData() {
        return this.args.phoneCallData;
    }

    get duration() {
        let durationInSec = this.phoneCallData.duration_in_seconds;
        /*
        * Here we are supporting old version of duration data. 
        * Ex: '09:03' which 09 mins and 03 sec
        */
       if(!durationInSec){
        const duration = this.phoneCallData.duration;
        const durationArr = duration.split(':');
        durationInSec = parseInt(durationArr[0]) * this.minuteInSeconds + parseInt(durationArr[1]);
       }
       /*
       * Here we are displaying duration in format of
       * 1 hour 5 minutes 3 seconds
       * 2 minutes
       */
        let hours = Math.floor(durationInSec / (60 * 60));
        let minutes = Math.floor((durationInSec % (60 * 60)) / 60);
        let seconds = durationInSec % 60;
        hours = hours ? `${hours} ${this.intl.t('fs.common.date.hours_full', {difference: hours})}` : '';
        minutes = minutes ? `${minutes} ${this.intl.t('fs.common.date.mins_full', {difference: minutes})}` : '';
        seconds = seconds ? `${seconds} ${this.intl.t('fs.common.date.secs_full', {difference: seconds})}` : '';
        return `${hours} ${minutes} ${seconds}`;
    }

    get isDurationExist() {
        return this.phoneCallData.duration_in_seconds || this.phoneCallData.duration;
    }

    get phoneCallForConversation() {
        return this.args.source === "conversation-card";
    }

    get callTypeLabel() {
        let label = this.typeKey["label"];
        return this.intl.t(`fs.tickets.conversations.${label}`)
    }

    get phoneCallFromToData() {
        let connectingTerm = this.typeKey["connecting_term"];
        return `${this.phoneCallData.from} ${connectingTerm} ${this.phoneCallData.to}`;
    }

    get isAbandonedCall() {
		return this.phoneCallData.type === ABANDONED_CALL_TYPE;
	}

    // To check if phonecall data contains only call_id or not
    // If it contains call_id alone, thats an invalid call and phonecall details should not be shown
    get isInValidPhoneCall() {
        return Object.keys(this.phoneCallData)?.length === 1 && ("call_id" in this.phoneCallData)
    }

    get typeKey() {
        let typeHash = PHONE_CALL_TYPES[this.phoneCallData.type];
        if (this.phoneCallForConversation || !typeHash) {
            typeHash = PHONE_CALL_TYPES["default"];
        }
        return typeHash;
    }
}
