import Service from '@ember/service';

// TODO:: Currently, its scoped for dashbaord model. It should
// be changed as generic.

export default class PageNavValidationService extends Service {
  currentInstance = null;
  get isModelDirty() {
    if (this.currentInstance) {
      let widgetDirtyArray = [];

      if (this.currentInstance.widgets) {
        this.currentInstance.widgets.forEach((item) => {
          widgetDirtyArray.push(item.hasDirtyAttributes);
        });
      }

      let isModelDirty = this.currentInstance.hasDirtyAttributes;
      let isWidgetsDirty = widgetDirtyArray.includes(true) || false;

      return isModelDirty || isWidgetsDirty;
    }

    return false;
  }
}
