import { createElement } from '@lwc/engine-dom';
import FemHome from 'c/femHome';

describe('c-fem-home', () => {
    afterEach(() => {
        // The jsdom instance is shared across test cases in a single file so reset the DOM
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('renders the component with header', () => {
        // Arrange
        const element = createElement('c-fem-home', {
            is: FemHome
        });

        // Act
        document.body.appendChild(element);

        // Assert
        const header = element.shadowRoot.querySelector('.fem-header h1');
        expect(header).toBeTruthy();
        expect(header.textContent).toBe('Field Bulk Encryption Manager');
    });

    it('shows permission warning by default', () => {
        // Arrange
        const element = createElement('c-fem-home', {
            is: FemHome
        });

        // Act
        document.body.appendChild(element);

        // Assert
        const warningBanner = element.shadowRoot.querySelector('.slds-notify_alert');
        expect(warningBanner).toBeTruthy();
    });

    it('displays object list and field placeholder', () => {
        // Arrange
        const element = createElement('c-fem-home', {
            is: FemHome
        });

        // Act
        document.body.appendChild(element);

        // Assert
        const leftPane = element.shadowRoot.querySelector('.fem-left-pane');
        const rightPane = element.shadowRoot.querySelector('.fem-right-pane');
        expect(leftPane).toBeTruthy();
        expect(rightPane).toBeTruthy();
    });

    it('has action buttons in header', () => {
        // Arrange
        const element = createElement('c-fem-home', {
            is: FemHome
        });

        // Act
        document.body.appendChild(element);

        // Assert
        const actionButtons = element.shadowRoot.querySelectorAll('.fem-actions lightning-button');
        expect(actionButtons.length).toBe(4); // 暗号化、暗号化解除、停止、CSVエクスポート
    });
});