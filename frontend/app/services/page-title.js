// File added to prevent the page title getting removed when redirecting from Ember modules to Non-ember modules.
// Issue will occur only on PJAX navigation

// On destroy of the application template, the page-title addon removes the title tag value from the head tag.
// While this would be the expected behavior for full Ember apps, it is not for a hybrid approach such as ours.

// So to prevent this, we are setting the title tag value from the global window on ember app destroy.
// object ('current_title'). You can refer this prop in rails application(maincontent.html.erb).
import EmberPageTitleService from 'ember-page-title/services/page-title';

export default class PageTitleService extends EmberPageTitleService {
    titleDidUpdate(title) {
        // when title is null, it means we are moving out of ember app.
        if(!title) {
            let titleDom = document.querySelector('head title');
            titleDom.text = window.current_title;
        }
    }
}