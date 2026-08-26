/*
 Handles the show/hide of beta feedback button in header during router change in ember
 Called after every successful route change
*/
import window from 'ember-window-mock';

export default function handleBetaFBWidgetChanges() {
  window.showHideBetaFeedbackBtn?.(window.location.pathname);
}
