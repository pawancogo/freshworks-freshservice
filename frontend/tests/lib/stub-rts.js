
const rtsMock = function(options) {
  this.options = options;

	this.traceId = 'mock-rts-trace-id';
	this.channels = [];
	console.log('new rts mock created');
	setTimeout(() => this.options.onConnect(), 500);
}


rtsMock.prototype = {
	subscribeSocket(channelName, callback, opts) {
		this.channels.push({channelName, opts});
		setTimeout(() => callback(), 500);
		return true;
	},
	unsubscribeSocket(channelName, callback) {
		setTimeout(() => callback(), 500);
		return true;
	},
	channelWho(channelName, callback) {
		setTimeout(() => callback(), 500);
		return true;
	},
	close() {
		return true;
	},

	// Mock method to push messages to the channel
	pushMockMessage(channelName, message) {
		this.channels.forEach((channel) => {
			if (channel.channelName === channelName) {
				channel.opts.messageHandler({ msg: JSON.stringify(message) });
			}
		});
	}
}

const stubRTS = (methodOverrides = {}) => {
	window.RTS = null;
	rtsMock.prototype = Object.assign(rtsMock.prototype, methodOverrides);
	window.RTS = rtsMock;
	return rtsMock;
}

const destroyRTS = () => {
	window.RTS = null;
}

export { stubRTS, destroyRTS };
