
import optionsComponent from 'ember-power-select/components/power-select/options';

// extending the options component from power select
export default optionsComponent.extend({

  checkVisibility(el) {
    let loadMoreElement =  el?.lastElementChild;

    if(loadMoreElement) {
      let bounding = loadMoreElement.getBoundingClientRect();
      let isLoaderMorePresent = loadMoreElement.classList.contains('ember-power-select-option-load-more');
      let isWithinVerticalViewPort = bounding.top >= 0 && bounding.bottom <= window.innerHeight;
      let isWithinHorizontalViewPort = bounding.left >= 0 && bounding.right <= window.innerWidth;

      if (isLoaderMorePresent && isWithinVerticalViewPort && isWithinHorizontalViewPort) {
        return this.loadMore();
      }
    }
  },
  
  // eslint-disable-next-line
  didRender() {
    this._super(...arguments);
    this.checkVisibility(this.element)
  }

});
