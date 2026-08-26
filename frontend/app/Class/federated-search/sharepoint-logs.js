import { getOwner } from '@ember/application';
import TimeUtil from 'freshservice/utils/time-util';

class Log {

	constructor(serviceContext, log){
		this.moment = serviceContext.moment;
		this.dateTimeFormats = serviceContext.dateTimeFormats;
		this.log=log;
		return this;
	}

	get id(){
		return this.log?.id;
	}

	get details(){
		return this.log?.detail || '-';
	}

	get startTime(){
		return 	this.absoluteTime(this.log?.start_time);
	}

	get docsAdded(){
		return this.count('docs_added');
	}

	get docsDeleted(){
		return this.count('docs_deleted');
	}

	get docsModified(){
		return this.count('docs_modified');
	}

	get docsFailed(){
		return this.count('docs_failed');
	}

	get status(){
		return this.log?.status;
	}

	count(key){
		return this.log?.[key] || 0
	}

	absoluteTime(time){
		return TimeUtil.getAbsoluteDateTextWithoutSecs(time, this.moment, this.dateTimeFormats);
	}
}

function createLogInstance(context, log, parent){
	parent.owner = getOwner(context);
	const moment = parent.owner.lookup('service:moment');
	const dateTimeFormats = parent.owner.lookup('service:dateTimeFormats');

	return new Log({moment, dateTimeFormats}, log);
}

class SharepointLogs {
	constructor(context, logs) {
		return logs.map(log => createLogInstance(context, log, this));
	}
}

class SharepointLog {
	constructor(context, log) {
		return createLogInstance(context, log, this);
	}
}

export { SharepointLogs, SharepointLog };
