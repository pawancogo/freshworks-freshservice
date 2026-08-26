import Component from '@glimmer/component';

import { run } from '@ember/runloop';

export default class ServiceCategoryListSidebar extends Component {

  // Getting the category into the view port for better UX
  scrollToActiveCategory() {
    run.next(() => {
      let categoryElems = '#category-container .category-item';
      let activeElem = document.querySelector(`${categoryElems}.active`);
    
      if(activeElem) {
        let activeIndex = parseInt(activeElem.getAttribute('data-list-index'));
        if(activeIndex > 10) {
          // Not scrolling to the exact active link, as it will make the active element top of the list
          // To let users know that there are links available above the visible links also, we are targetting two links above the actual active link
          document.querySelector(`${categoryElems}[data-list-index="${activeIndex - 2}"]`).scrollIntoView({
            behavior: 'smooth'
          });
        }
      }
    });
  }
}
