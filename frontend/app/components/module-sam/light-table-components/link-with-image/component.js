import Component from '@ember/component';
import { computed } from '@ember/object';

export default Component.extend({
    imageUrl: computed('column.loadLogo', function () {
        return this.column.loadLogo 
        ? this.get('row.directoryRef.logoUrl')
        : undefined
    }),
});
