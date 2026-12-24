import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import { withFetchProgressIndicator } from './remote-calls.js';

function isHidden(element: HTMLElement): boolean {
  return element.hidden || element.style.display === 'none' || getComputedStyle(element).display === 'none';
}

describe('withFetchProgressIndicator', () => {
  beforeEach(() => {
    document.body.innerHTML = `
      <style>
        #fetch-error, #fetch-in-progress { display: none; }
      </style>
      <small id="fetch-in-progress">Fetching address...</small>
      <small id="fetch-error">There was an error fetching info for your address.</small>
    `;
  });

  afterEach(() => {
    vi.useRealTimers();
    document.body.innerHTML = '';
  });

  it('returns the wrapped result and keeps the error hidden', async () => {
    const result = await withFetchProgressIndicator(async () => 'ok');

    expect(result).toBe('ok');
    expect(isHidden(document.getElementById('fetch-error')!)).toBe(true);
    expect(isHidden(document.getElementById('fetch-in-progress')!)).toBe(true);
  });

  it('shows the spinner only after the fetch is still running', async () => {
    vi.useFakeTimers();
    let finish: ((value: string) => void) | undefined;
    const pending = withFetchProgressIndicator(
      () => new Promise<string>((resolve) => {
        finish = resolve;
      }),
    );

    expect(isHidden(document.getElementById('fetch-in-progress')!)).toBe(true);

    await vi.advanceTimersByTimeAsync(499);
    expect(isHidden(document.getElementById('fetch-in-progress')!)).toBe(true);

    await vi.advanceTimersByTimeAsync(1);
    expect(isHidden(document.getElementById('fetch-in-progress')!)).toBe(false);

    finish?.('done');
    await expect(pending).resolves.toBe('done');
    expect(isHidden(document.getElementById('fetch-in-progress')!)).toBe(true);
  });

  it('shows the error and rethrows when the wrapped call fails', async () => {
    await expect(
      withFetchProgressIndicator(async () => {
        throw new Error('network');
      }),
    ).rejects.toThrow('network');

    expect(isHidden(document.getElementById('fetch-error')!)).toBe(false);
    expect(isHidden(document.getElementById('fetch-in-progress')!)).toBe(true);
  });
});
