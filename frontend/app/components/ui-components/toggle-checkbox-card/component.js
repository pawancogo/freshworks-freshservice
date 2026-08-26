import Component from '@glimmer/component';

export default class UiComponentsToggleCheckboxCardComponent extends Component {
    get isModernUI() {
        return window.mode === 'modern-ui';
    }
}
