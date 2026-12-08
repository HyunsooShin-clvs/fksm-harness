({
    doInit: function(component, event, helper) {
        if (!document.getElementById('sealNewRecordModalStyle')) {
            var style = document.createElement('style');
            style.id = 'sealNewRecordModalStyle';
            style.textContent =
                '.sealNewRecordModal .slds-modal__container {' +
                '    width: 80vw !important;' +
                '    max-width: 80vw !important;' +
                '}';
            document.head.appendChild(style);
        }

        $A.createComponent(
            'c:sealNewRecord',
            {},
            function(content, status) {
                if (status !== 'SUCCESS') {
                    console.error('[Aura_SealNewRecord] 컴포넌트 생성 실패:', status);
                    return;
                }

                // closemodal 이벤트에 담긴 recordId 임시 저장용
                var savedRecordId = null;

                component.find('overlayLib').showCustomModal({
                    header: '새 Seal List',
                    body: content,
                    showCloseButton: true,
                    cssClass: 'sealNewRecordModal',
                    closeCallback: function() {
                        if (savedRecordId) {
                            // 저장 성공 → 새 레코드 상세 페이지로 이동
                            var navEvt = $A.get('e.force:navigateToSObject');
                            navEvt.setParams({ recordId: savedRecordId, slideDevName: 'detail' });
                            navEvt.fire();
                        } else {
                            // 취소 또는 X → 이전 페이지로 이동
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