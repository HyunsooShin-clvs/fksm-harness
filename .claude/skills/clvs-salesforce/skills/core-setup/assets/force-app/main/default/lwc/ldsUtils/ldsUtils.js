/**
 * CLVS Core — LWC 공통 유틸
 * 설치·갱신: /clvs-salesforce:core-setup (프로젝트에서 고치면 갱신 때 차이를 사람이 확인한다)
 *
 * import { reduceErrors, showErrorToast, showSuccessToast } from 'c/ldsUtils';
 *
 *   async handleSubmit() {
 *       this.isLoading = true;
 *       try {
 *           await submitQuote({ quoteId: this.recordId });
 *           showSuccessToast(this, LABEL_SUBMITTED);
 *       } catch (error) {
 *           showErrorToast(this, error);
 *       } finally {
 *           this.isLoading = false;
 *       }
 *   }
 *
 * Apex 는 ControllerErrorHandler.toAuraException 으로 사용자용 메시지만 던진다. 여기서는 그 메시지를 꺼내 보여준다.
 */
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import CORE_ERROR_TITLE from '@salesforce/label/c.Core_ErrorTitle';
import CORE_SUCCESS_TITLE from '@salesforce/label/c.Core_SuccessTitle';
import CORE_UNEXPECTED_ERROR from '@salesforce/label/c.Core_UnexpectedError';

function messagesOfFieldErrors(fieldErrors) {
    const messages = [];
    if (fieldErrors && typeof fieldErrors === 'object') {
        Object.keys(fieldErrors).forEach((field) => {
            const list = fieldErrors[field];
            (Array.isArray(list) ? list : [list]).forEach((item) => {
                if (item && item.message) {
                    messages.push(item.message);
                }
            });
        });
    }
    return messages;
}

function messagesOf(error) {
    if (!error) {
        return [];
    }
    if (typeof error === 'string') {
        return [error];
    }
    const body = error.body;
    // UI API 조회 오류: body 가 배열
    if (Array.isArray(body)) {
        return body.map((item) => item && item.message).filter(Boolean);
    }
    if (body && typeof body === 'object') {
        // UI API 저장 오류: body.output.errors / body.output.fieldErrors
        const output = body.output;
        if (output) {
            const outputMessages = (output.errors || [])
                .map((item) => item && item.message)
                .concat(messagesOfFieldErrors(output.fieldErrors))
                .filter(Boolean);
            if (outputMessages.length) {
                return outputMessages;
            }
        }
        // Apex DML 오류가 감싸지지 않고 올라온 경우: body.pageErrors / body.fieldErrors
        const apexMessages = (body.pageErrors || [])
            .map((item) => item && item.message)
            .concat(messagesOfFieldErrors(body.fieldErrors))
            .filter(Boolean);
        if (apexMessages.length) {
            return apexMessages;
        }
        // Apex 예외(AuraHandledException 등): body.message
        if (typeof body.message === 'string' && body.message) {
            return [body.message];
        }
    }
    // JS 오류
    if (typeof error.message === 'string' && error.message) {
        return [error.message];
    }
    if (error.statusText) {
        return [error.statusText];
    }
    return [];
}

/**
 * LDS·Apex·JS 오류(단건 또는 배열)에서 사용자에게 보여줄 메시지 목록을 꺼낸다.
 * @param {*} errors
 * @returns {string[]}
 */
export function reduceErrors(errors) {
    const list = Array.isArray(errors) ? errors : [errors];
    return list.reduce((messages, error) => messages.concat(messagesOf(error)), []);
}

/**
 * 오류 토스트. 메시지를 꺼내지 못하면 Core_UnexpectedError 문구를 보여준다.
 * @param {LightningElement} component 토스트를 띄울 컴포넌트 (this)
 * @param {*} error
 * @param {string} [title] 기본값 Core_ErrorTitle
 */
export function showErrorToast(component, error, title) {
    const messages = reduceErrors(error);
    component.dispatchEvent(
        new ShowToastEvent({
            title: title || CORE_ERROR_TITLE,
            message: messages.length ? messages.join('\n') : CORE_UNEXPECTED_ERROR,
            variant: 'error',
            mode: 'sticky'
        })
    );
}

/**
 * 완료 토스트.
 * @param {LightningElement} component 토스트를 띄울 컴포넌트 (this)
 * @param {string} message 보여줄 문구 (Custom Label)
 * @param {string} [title] 기본값 Core_SuccessTitle
 */
export function showSuccessToast(component, message, title) {
    component.dispatchEvent(
        new ShowToastEvent({
            title: title || CORE_SUCCESS_TITLE,
            message,
            variant: 'success'
        })
    );
}
