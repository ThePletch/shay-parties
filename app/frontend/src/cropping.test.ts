import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

class FakeImage {
  onload: (() => void) | null = null;
  height = 1000;
  width = 500;
  set src(_value: string) {
    queueMicrotask(() => {
      this.onload?.();
    });
  }
}

function cropMarkup(initialYOffset: string): string {
  return `
    <div id="event-photo-crop">
      <div class="event-photo-frame" style="width: 250px; height: 66px;">
        <img id="photo-preview" src="https://example.test/photo.png" data-initial-y-offset="${initialYOffset}" />
      </div>
    </div>
    <input id="event_photo" type="file" />
    <input id="event_photo_crop_y_offset" type="hidden" value="${initialYOffset}" />
  `;
}

async function waitForJqueryReady(): Promise<void> {
  const jquery = (await import('jquery')).default;
  await new Promise<void>((resolve) => {
    jquery(() => {
      resolve();
    });
  });
}

async function loadCropping(): Promise<typeof import('./cropping.js')> {
  vi.resetModules();
  const cropping = await import('./cropping.js');
  await waitForJqueryReady();
  return cropping;
}

describe('header photo cropping', () => {
  beforeEach(() => {
    vi.stubGlobal('Image', FakeImage);
    document.body.innerHTML = cropMarkup('40');
  });

  afterEach(() => {
    vi.unstubAllGlobals();
    document.body.innerHTML = '';
  });

  it('keeps the saved crop offset on first load', async () => {
    await loadCropping();
    await vi.waitFor(() => {
      expect((document.getElementById('photo-preview') as HTMLImageElement).style.objectPosition).not.toBe('');
    });

    expect((document.getElementById('event_photo_crop_y_offset') as HTMLInputElement).value).toBe('40');
    expect((document.getElementById('photo-preview') as HTMLImageElement).style.objectPosition).toBe('0px -20px');
  });

  it('resets the crop offset when a new photo is chosen', async () => {
    vi.spyOn(URL, 'createObjectURL').mockReturnValue('blob:photo');
    await loadCropping();
    await vi.waitFor(() => {
      expect((document.getElementById('event_photo_crop_y_offset') as HTMLInputElement).value).toBe('40');
    });

    const input = document.getElementById('event_photo') as HTMLInputElement;
    const file = new File(['photo'], 'party.png', { type: 'image/png' });
    Object.defineProperty(input, 'files', { value: [file] });
    input.dispatchEvent(new Event('change'));

    await vi.waitFor(() => {
      expect((document.getElementById('photo-preview') as HTMLImageElement).getAttribute('src')).toBe('blob:photo');
    });
    expect((document.getElementById('event_photo_crop_y_offset') as HTMLInputElement).value).toBe('0');
  });

  it('does not change the offset while the crop frame has no width', async () => {
    document.body.innerHTML = cropMarkup('40');
    document.querySelector<HTMLElement>('.event-photo-frame')!.style.width = '0px';
    document.querySelector<HTMLElement>('.event-photo-frame')!.style.height = '0px';
    const cropping = await loadCropping();
    await Promise.resolve();

    cropping.refreshHeaderPhotoCrop();

    expect((document.getElementById('event_photo_crop_y_offset') as HTMLInputElement).value).toBe('40');
  });
});
