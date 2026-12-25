function setHidden(element: Element | null, hidden: boolean): void {
  if (element instanceof HTMLElement) {
    element.hidden = hidden;
  }
}

function commentIdFrom(element: HTMLElement): string {
  return element.dataset['id'] ?? '';
}

function replyForm(commentId: string): HTMLElement | null {
  return document.querySelector(`.reply-form[data-id="${CSS.escape(commentId)}"]`);
}

function replyButton(commentId: string): HTMLElement | null {
  return document.querySelector(`.reply-button[data-id="${CSS.escape(commentId)}"]`);
}

function editButton(commentId: string): HTMLElement | null {
  return document.querySelector(`.edit-button[data-id="${CSS.escape(commentId)}"]`);
}

function commentForm(commentId: string): HTMLElement | null {
  return document.querySelector(`.comment-form[data-id="${CSS.escape(commentId)}"]`);
}

function commentButton(commentId: string): HTMLElement | null {
  return document.querySelector(`.comment-button[data-id="${CSS.escape(commentId)}"]`);
}

function bindOnce(element: HTMLElement, handler: () => void): void {
  if (element.dataset['commentActionReady'] === 'true') {
    return;
  }
  element.dataset['commentActionReady'] = 'true';
  element.addEventListener('click', handler);
}

export function initComments(root: ParentNode = document): void {
  root.querySelectorAll('.edit-form, .reply-form, .comment-form').forEach((form) => {
    setHidden(form, true);
  });

  root.querySelectorAll<HTMLElement>('.edit-button').forEach((button) => {
    bindOnce(button, () => {
      const commentId = commentIdFrom(button);
      setHidden(button, true);
      setHidden(document.getElementById(`comment-${commentId}-edit`), false);
      setHidden(document.getElementById(`comment-${commentId}-body`), true);
    });
  });

  root.querySelectorAll<HTMLElement>('.reply-button').forEach((button) => {
    bindOnce(button, () => {
      const commentId = commentIdFrom(button);
      setHidden(button, true);
      setHidden(replyForm(commentId), false);
    });
  });

  root.querySelectorAll<HTMLElement>('.cancel-reply').forEach((button) => {
    bindOnce(button, () => {
      const commentId = commentIdFrom(button);
      setHidden(replyForm(commentId), true);
      setHidden(replyButton(commentId), false);
    });
  });

  root.querySelectorAll<HTMLElement>('.cancel-edit').forEach((button) => {
    bindOnce(button, () => {
      const commentId = commentIdFrom(button);
      setHidden(document.getElementById(`comment-${commentId}-edit`), true);
      setHidden(document.getElementById(`comment-${commentId}-body`), false);
      setHidden(editButton(commentId), false);
    });
  });

  root.querySelectorAll<HTMLElement>('.comment-button').forEach((button) => {
    bindOnce(button, () => {
      const commentId = commentIdFrom(button);
      setHidden(button, true);
      setHidden(commentForm(commentId), false);
    });
  });

  root.querySelectorAll<HTMLElement>('.cancel-comment').forEach((button) => {
    bindOnce(button, () => {
      const commentId = commentIdFrom(button);
      setHidden(commentForm(commentId), true);
      setHidden(commentButton(commentId), false);
    });
  });
}
