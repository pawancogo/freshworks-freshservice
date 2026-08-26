import {
    create,
    text,
    collection,
    isVisible,
    triggerable
} from 'ember-cli-page-object';

let pills = '[data-test-id=ui-pills]';
let pillsEmpty = '[data-test-id=ui-pills-empty]';
let remainingPills = '[data-test-id=remaining-pills]';
let remainingPillsButton = '[data-test-id=remaining-pills-button]';

export default create({

    //text
    pillsEmptyText: text(pillsEmpty),
    remainingPillsCount: text(remainingPillsButton),

    // visible
    isRemainingPillsButtonVisible: isVisible(remainingPillsButton),

    //triggerable
    checkRemainingPills: triggerable('mouseover', remainingPillsButton),

    //collection
    visiblePills: collection(pills),
    pillsOnHover: collection(remainingPills)

});
