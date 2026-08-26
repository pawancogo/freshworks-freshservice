import {
  isUnauthorizedResponse,
  isForbiddenResponse
} from 'ember-fetch/errors';
import window from 'ember-window-mock';

// function removeElement(elementId){
// 	var element = document.getElementById(elementId);
//   element.parentNode.removeChild(element);
// }

function hideAppLoading() {
  var element = document.getElementById("page_loader");
  element && element.classList.add("hide");
  // removeElement('app-error');
}
let hasError = false;

function handleAppInitError(error, message = 'We encountered an unexpected problem (check your network connection).') {
  if (hasError) {
    return;
  }
  hasError = true;
  if (isUnauthorizedResponse(error) || isForbiddenResponse(error)) {
    // Using ember set was giving some problems. Hence using Cookies.set
    let path = window.location.pathname;

    if (path.includes('solutions')) {
        path = path.replace('/a/', '/support/');
    } else {
      path = '/support/login';
    }

    window.location.href = path;
    return;
  }

  document.getElementById('app-error-text').innerHTML = message;
  document.getElementById('app-error').style.display = 'block';
  document.title = 'Helpdesk | Error';
  setTimeout(() => {
    // eslint-disable-next-line no-self-assign
    window.location.href = window.location.href;
  }, 15000);
}

export { hideAppLoading, handleAppInitError };
