import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

function isHidden(element: HTMLElement): boolean {
  return element.hidden || element.style.display === 'none' || getComputedStyle(element).display === 'none';
}

function commentMarkup(): string {
  return `
    <div class="card comment" id="comment-1">
      <div class="comment-body" id="comment-1-body">See you there</div>
      <div class="edit-form" id="comment-1-edit">
        <textarea>See you there</textarea>
        <a class="cancel-edit" data-id="1">Cancel</a>
      </div>
      <div class="reply-form" data-id="1">
        <textarea></textarea>
        <a class="cancel-reply" data-id="1">Cancel</a>
      </div>
      <a class="reply-button" data-id="1">Reply</a>
      <a class="edit-button" data-id="1">Edit</a>
    </div>
    <a class="comment-button" data-id="new">Write a comment</a>
    <div class="comment-form" data-id="new">
      <textarea></textarea>
      <a class="cancel-comment" data-id="new">Cancel</a>
    </div>
  `;
}

async function loadComments(): Promise<void> {
  vi.resetModules();
  await import('./comments.js');
  window.dispatchEvent(new Event('load'));
}

describe('comments', () => {
  beforeEach(() => {
    document.body.innerHTML = commentMarkup();
  });

  afterEach(() => {
    document.body.innerHTML = '';
  });

  it('hides comment forms until the matching action is used', async () => {
    await loadComments();

    expect(isHidden(document.querySelector<HTMLElement>('.edit-form')!)).toBe(true);
    expect(isHidden(document.querySelector<HTMLElement>('.reply-form')!)).toBe(true);
    expect(isHidden(document.querySelector<HTMLElement>('.comment-form')!)).toBe(true);
    expect(isHidden(document.querySelector<HTMLElement>('#comment-1-body')!)).toBe(false);
  });

  it('opens and cancels a reply form', async () => {
    await loadComments();

    document.querySelector<HTMLElement>('.reply-button')!.click();

    expect(isHidden(document.querySelector<HTMLElement>('.reply-form')!)).toBe(false);
    expect(isHidden(document.querySelector<HTMLElement>('.reply-button')!)).toBe(true);

    document.querySelector<HTMLElement>('.cancel-reply')!.click();

    expect(isHidden(document.querySelector<HTMLElement>('.reply-form')!)).toBe(true);
    expect(isHidden(document.querySelector<HTMLElement>('.reply-button')!)).toBe(false);
  });

  it('opens and cancels an edit form', async () => {
    await loadComments();

    document.querySelector<HTMLElement>('.edit-button')!.click();

    expect(isHidden(document.querySelector<HTMLElement>('#comment-1-edit')!)).toBe(false);
    expect(isHidden(document.querySelector<HTMLElement>('#comment-1-body')!)).toBe(true);
    expect(isHidden(document.querySelector<HTMLElement>('.edit-button')!)).toBe(true);

    document.querySelector<HTMLElement>('.cancel-edit')!.click();

    expect(isHidden(document.querySelector<HTMLElement>('#comment-1-edit')!)).toBe(true);
    expect(isHidden(document.querySelector<HTMLElement>('#comment-1-body')!)).toBe(false);
    expect(isHidden(document.querySelector<HTMLElement>('.edit-button')!)).toBe(false);
  });

  it('opens and cancels the new comment form', async () => {
    await loadComments();

    document.querySelector<HTMLElement>('.comment-button')!.click();

    expect(isHidden(document.querySelector<HTMLElement>('.comment-form')!)).toBe(false);
    expect(isHidden(document.querySelector<HTMLElement>('.comment-button')!)).toBe(true);

    document.querySelector<HTMLElement>('.cancel-comment')!.click();

    expect(isHidden(document.querySelector<HTMLElement>('.comment-form')!)).toBe(true);
    expect(isHidden(document.querySelector<HTMLElement>('.comment-button')!)).toBe(false);
  });
});
