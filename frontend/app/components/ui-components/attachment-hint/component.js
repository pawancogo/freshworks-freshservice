import Component from '@glimmer/component';
import { reads } from 'macro-decorators';

export default class AttachmentHintComponent extends Component {
    @reads('args.hint') hint;
    get hintData() {
        let allowedFileTypes = this.hint;
        let displayLimit = 4;
        let maxChars = 20;

        if (!Array.isArray(allowedFileTypes) || allowedFileTypes.length === 0) {
          return null;
        }
    
        // Helper to apply ellipsis for long file types
        const truncate = (type) => {
          if (typeof type !== 'string') return type;
          return type.length > maxChars ? `${type.slice(0, maxChars)}…` : type;
        };
    
        let truncatedTypes = allowedFileTypes.map(truncate);
    
        let displayedTypes = truncatedTypes.slice(0, displayLimit);
        let remainingTypes = truncatedTypes.slice(displayLimit);
    
        return {
          baseHintMessage: displayedTypes.join(', '),
          remainingTypesToolTip: remainingTypes.join(', '),
          remainingTypesCount: remainingTypes.length,
        };
    }
}