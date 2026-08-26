/**
* Component: UiComponentsAudioRecordingComponent
*
* FOR: slack:@preethi-sathiyanarayanan

* Description: 
*   Component to play audio files.
*   Utilises ember-hifi addon.
*   Right now we have only freshcaller usecases in FS.
*   But the component has logic to support an audio if an url is provided(only dev tested).
*
* Options :
*    1. url => URL which fetches the audio file (either gives the file or returns a promise)
*    2. isFreshCallerRecording => Mark true if its a freshcaller recorded audio file
*       a. fcCallId => Freshcaller call id used to get the audio's S3 url
*       b. recordingStatus => string to indicate the freshcaller audio has been processed
*
* Enhancements Todo :
*   1. Volume control
*
*  Example :
*   1. <UiComponents::AudioRecording
*       @url={{'https://saySomeS3AudioFileUrl.mp3'}}
*      />
*
*   2. Freshcaller Notes :
*      <UiComponents::AudioRecording
*       @isFreshCallerRecording={{true}}
*       @fcCallId={{@conversation.phoneCallData.call_id}}
*       @recordingStatus={{@conversation.phoneCallData.recording_status}}
*      /> 
*/

import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { loc } from '@ember/string';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';

import { URLS } from 'freshservice/constants/app-constants';

const FC_RECORDING_COMPLETED = 'completed';
const GENERIC_ERROR = 'fs.errors.something_went_wrong';

export default class UiComponentsAudioRecordingComponent extends Component {
	@service hifi;
	@service moment;
	@service fetch
	@service flashMessages

	@tracked soundObject = null;

	get fcCallRecNotCompleted(){
		return this.args.isFreshCallerRecording && (this.args.recordingStatus !== FC_RECORDING_COMPLETED)
	}

	get initialState(){
		return (this.consumedDuration == this.totalDuration) && !(this.soundObject?.isPlaying);
	}

	get consumedDuration(){
		let position = this.soundObject?.position;
		return (position) ? this.secondsToMinutes(position) : '00:00';
	}

	get totalDuration(){
		let duration = this.soundObject?.duration;
		return duration ? this.secondsToMinutes(duration) : '00:00';
	}

	get seekStyle(){
		let positionVal = this.soundObject?.position;
		return `--min: 0; --max: ${this.soundObject?.duration || 100};  --val: ${positionVal || 0}`;
	}

	get currentAudioVal(){
		return this.soundObject?.position || 0;
	}

	@action
	onDestroy(){
		if (this.soundObject) {
			this.soundObject.stop();
		}
	}

	@action
	togglePlay() {
		let url = this.args.url;
		if (this.soundObject) {
			this.play();
		} else if (this.args.isFreshCallerRecording) {
			this.getFCRecordingSource.perform();
		} else if (isPresent(url)) {
			this.loadSoundObjectFromUrl(url);
		}
	}

	@(task(function*() {
		let queryParams = `?recording[fc_call_id]=${this.args.fcCallId}`
		yield this.fetch.request(loc(`${URLS.FC_AUDIO_FETCH_URL}${queryParams}`), { method: 'GET' }).then((res) => {
				this.loadSoundObjectFromUrl(res.recording.url);
			}).catch((/*e*/) => {
				this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
			})
	})) getFCRecordingSource


	@action
	seek(event) {
		this.soundObject.position = event.target.value;
	}

	secondsToMinutes(millis) {
		//todo : See if we can use some moment library utility for this computation if time permits
		var minutes = Math.floor(millis / 60000);
		var seconds = ((millis % 60000) / 1000).toFixed(0);
		minutes = (minutes < 10) ? `0${minutes}` : minutes;
		seconds = (seconds < 10) ? `0${seconds}` : seconds;
		return `${minutes}:${seconds}`;
	}

	play() {
		let soundObject = this.soundObject;
		if (!this.isDestroyed) {
			if (soundObject.isPlaying) {
				soundObject.pause();
			} else {
				soundObject.play();
			}
		}
	}

	loadSoundObjectFromUrl(url) {
		this.hifi.load(url).then(this._setSoundObject.bind(this))
			.catch(this._handleSoundLoadError.bind(this));
	}

	_setSoundObject(soundObj) {
		if (!this.isDestroyed) {
			this.soundObject = soundObj.sound;
			this.play();
		}
	}

	_handleSoundLoadError(error) {
		throw error;
	}
}
