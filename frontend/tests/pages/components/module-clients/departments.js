import { clickable, create, isPresent, collection, text } from 'ember-cli-page-object';
const addMemberField = '[data-test-id="add-member-section"] input';
const memberAssociationContainer = '.member-association-cont';

export default create({
    addMemberField: {
        scope: addMemberField,
        click: clickable,
    },
    memberAssociationContainerPresent: isPresent(memberAssociationContainer),
    associatedMembers: collection('.member-association', {
        clickRemove: clickable('.remove-action')
    }),
    additionalInfo: {
        scope: '.additional-department-info',
        isPresent: isPresent(),
        trigger: {
            scope: '.ui-accordion-header-trigger',
            click: clickable()
        },
        content: {
            scope: '.ui-accordion-panel-content',
            fields: collection('.field', {
                name: text('.name'),
                value: text('.value')
            })
        }
    }
})
