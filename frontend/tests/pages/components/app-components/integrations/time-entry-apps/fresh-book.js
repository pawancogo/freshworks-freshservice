import {
    create,
    isHidden,
    clickable,
    text
} from 'ember-cli-page-object';

const getDropdownButton = btnName => `[data-test-field-name="FreshBooks"] [data-test-field-name="${btnName}"] [role="button"]`;

export default create({
    isVisbile: isHidden("data-test-id='data-test-freshbooks-container'"),

    staffDropdownClick: clickable(getDropdownButton("staff")),
    clientDropdownClick: clickable(getDropdownButton("client")),
    projectDropdownClick: clickable(getDropdownButton("project")),
    serviceDropdownClick: clickable(getDropdownButton("service")),
    clickFirstListItem: clickable('.ember-power-select-options > li:nth-child(1)'),
    dropDownText: text('.ember-power-select-options > li:nth-child(1)')
    
    
})