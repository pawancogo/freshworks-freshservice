import {
	create,
	clickable,
	isVisible
} from 'ember-cli-page-object';

let logMeInWidget = '.logMeIn-widget';
let logMeInAccordion = '[data-test-id=logMeIn-collapsible]';
let remoteBtn = '.logMeIn-panel-container .remote-btn';
let session = '[data-test-id=generated-session]';
let resendInstruction = '.logMeIn-panel-container .gen-instruction';
let launchConsole = '.logMeIn-panel-container .tech-link';
let errorText = '.logMeIn-error';

export default create({

	logMeInIsVisible: isVisible(logMeInWidget),
	remoteBtnIsVisible: isVisible(remoteBtn),
	sessionIsVisible: isVisible(session),
	resendInstructionIsVisible: isVisible(resendInstruction),
	launchConsoleIsVisible: isVisible(launchConsole),
	errorTextVisible: isVisible(errorText),

	clickLogMeInAccordion: clickable(logMeInAccordion),
	clickRemoteBtn: clickable(remoteBtn),
	clickConsole: clickable(launchConsole)
});