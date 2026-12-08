/* eslint-disable */
({
    doInit: function(component, event, helper) {
        if (!document.getElementById('createCaseModalStyle')) {
            var style = document.createElement('style');
            style.id = 'createCaseModalStyle';
            style.textContent =
                '.createCaseModal .slds-modal__container {' +
                '    width: 80vw !important;' +
                '    max-width: 80vw !important;' +
                '}';
            document.head.appendChild(style);
        }

        $A.createComponent(
            'c:createCase',
            {},
            function(content, status) {
                if (status !== 'SUCCESS') {
                    console.error('[Aura_CreateCase] 컴포넌트 생성 실패:', status);
                    return;
                }

                var savedRecordId = null;

                component.find('overlayLib').showCustomModal({
                    header: 'Repair/AS 등록',
                    body: content,
                    showCloseButton: true,
                    cssClass: 'createCaseModal',
                    closeCallback: function() {
                        if (savedRecordId) {
                            var navEvt = $A.get('e.force:navigateToSObject');
                            navEvt.setParams({ recordId: savedRecordId, slideDevName: 'detail' });
                            navEvt.fire();
                        } else {
                            var navEvt = $A.get('e.force:navigateBack');
                            navEvt.fire();
                        }
                    }
                }).then(function(overlay) {
                    var el = content.getElement();
                    if (el) {
                        el.addEventListener('closemodal', function(evt) {
                            savedRecordId = evt.detail && evt.detail.recordId
                                ? evt.detail.recordId
                                : null;
                            overlay.close();
                        });
                    }
                });
            }
        );
    }
})