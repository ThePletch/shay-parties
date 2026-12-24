import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

vi.mock('flatpickr', () => ({
  default: vi.fn(),
}));

function formMarkup(): string {
  return `
    <input id="event_address_id" />
    <input id="event_address_attributes_street" value="" />
    <input id="event_address_attributes_street2" value="" />
    <input id="event_address_attributes_city" value="" />
    <input id="event_address_attributes_state" value="" />
    <input id="event_address_attributes_zip_code" value="" />
    <style>
      #fetch-error, #fetch-in-progress { display: none; }
    </style>
    <small id="fetch-in-progress">Fetching address...</small>
    <small id="fetch-error">There was an error fetching info for your address.</small>
    <div id="event-location-summary">
      <div id="event-location-filled" hidden>
        <p id="event-location-line"></p>
        <button id="event-location-change" type="button">Change</button>
      </div>
      <button id="event-location-add" type="button">Add a location</button>
    </div>
    <div id="event-location-editor" hidden>
      <button id="event-location-done" type="button">Done</button>
    </div>
    <input id="event_requires_testing" type="checkbox" />
    <p id="event-testing-help" hidden>Guests see a note on the event page.</p>
    <input id="event_photo" type="file" />
    <label id="event-photo-add">Add a header photo</label>
    <div id="event-photo-chosen" hidden>
      <img id="event-photo-thumb" alt="" />
      <div id="event-photo-name"></div>
      <button id="event-photo-crop-toggle" type="button" data-show-label="Adjust crop" data-hide-label="Hide crop" aria-expanded="false">Adjust crop</button>
    </div>
    <div id="event-photo-crop" hidden>
      <div class="event-photo-frame">
        <img id="photo-preview" data-initial-y-offset="0" />
      </div>
    </div>
    <input id="event_photo_crop_y_offset" type="hidden" value="0" />
    <input class="datetimepicker" />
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

async function loadForm(): Promise<void> {
  vi.resetModules();
  await import('./form.js');
  await waitForJqueryReady();
}

describe('event form', () => {
  beforeEach(() => {
    document.body.innerHTML = formMarkup();
    vi.stubGlobal('fetch', vi.fn());
  });

  afterEach(() => {
    vi.unstubAllGlobals();
    document.body.innerHTML = '';
  });

  it('opens and closes the location editor and updates the summary', async () => {
    await loadForm();

    document.getElementById('event-location-add')!.click();
    expect(document.getElementById('event-location-editor')!.hidden).toBe(false);
    expect(document.getElementById('event-location-summary')!.hidden).toBe(true);

    (document.getElementById('event_address_attributes_street') as HTMLInputElement).value = '1 Main Street';
    (document.getElementById('event_address_attributes_city') as HTMLInputElement).value = 'Albuquerque';
    (document.getElementById('event_address_attributes_state') as HTMLInputElement).value = 'NM';
    (document.getElementById('event_address_attributes_zip_code') as HTMLInputElement).value = '12354';

    document.getElementById('event-location-done')!.click();

    expect(document.getElementById('event-location-editor')!.hidden).toBe(true);
    expect(document.getElementById('event-location-summary')!.hidden).toBe(false);
    expect(document.getElementById('event-location-line')!.textContent).toBe('1 Main Street, Albuquerque, NM 12354');
    expect(document.getElementById('event-location-filled')!.hidden).toBe(false);
    expect(document.getElementById('event-location-add')!.hidden).toBe(true);
  });

  it('shows testing help when the testing checkbox is checked', async () => {
    await loadForm();

    const checkbox = document.getElementById('event_requires_testing') as HTMLInputElement;
    checkbox.checked = true;
    checkbox.dispatchEvent(new Event('change'));

    expect(document.getElementById('event-testing-help')!.hidden).toBe(false);

    checkbox.checked = false;
    checkbox.dispatchEvent(new Event('change'));

    expect(document.getElementById('event-testing-help')!.hidden).toBe(true);
  });

  it('shows the chosen photo and opens the crop panel', async () => {
    vi.spyOn(URL, 'createObjectURL').mockReturnValue('blob:photo');
    await loadForm();

    const input = document.getElementById('event_photo') as HTMLInputElement;
    const file = new File(['photo'], 'party.png', { type: 'image/png' });
    Object.defineProperty(input, 'files', { value: [file] });
    input.dispatchEvent(new Event('change'));

    expect(document.getElementById('event-photo-add')!.hidden).toBe(true);
    expect(document.getElementById('event-photo-chosen')!.hidden).toBe(false);
    expect(document.getElementById('event-photo-name')!.textContent).toBe('party.png');
    expect((document.getElementById('event-photo-thumb') as HTMLImageElement).src).toContain('blob:photo');
    expect(document.getElementById('event-photo-crop')!.hidden).toBe(false);
    expect(document.getElementById('event-photo-crop-toggle')!.getAttribute('aria-expanded')).toBe('true');
    expect(document.getElementById('event-photo-crop-toggle')!.textContent).toBe('Hide crop');
  });

  it('toggles the crop panel from the adjust crop button', async () => {
    await loadForm();

    document.getElementById('event-photo-chosen')!.hidden = false;
    const toggle = document.getElementById('event-photo-crop-toggle')!;
    toggle.click();

    expect(document.getElementById('event-photo-crop')!.hidden).toBe(false);
    expect(toggle.getAttribute('aria-expanded')).toBe('true');

    toggle.click();

    expect(document.getElementById('event-photo-crop')!.hidden).toBe(true);
    expect(toggle.getAttribute('aria-expanded')).toBe('false');
    expect(toggle.textContent).toBe('Adjust crop');
  });

  it('fills and disables address fields from a prior address', async () => {
    await loadForm();
    const jquery = await import('jquery');
    const get = vi.spyOn(jquery.default, 'get').mockResolvedValue({
      street: '9 Oak Street',
      street2: 'Unit 2',
      city: 'Santa Fe',
      state: 'NM',
      zip_code: '87501',
    });

    const select = document.getElementById('event_address_id') as HTMLInputElement;
    select.value = '42';
    select.dispatchEvent(new Event('change'));
    await vi.waitFor(() => {
      expect((document.getElementById('event_address_attributes_street') as HTMLInputElement).value).toBe('9 Oak Street');
    });

    expect(get).toHaveBeenCalledWith({
      url: '/addresses/42/',
      headers: { Accept: 'application/json' },
    });
    expect((document.getElementById('event_address_attributes_street2') as HTMLInputElement).value).toBe('Unit 2');
    expect((document.getElementById('event_address_attributes_city') as HTMLInputElement).value).toBe('Santa Fe');
    expect((document.getElementById('event_address_attributes_state') as HTMLInputElement).disabled).toBe(true);
    expect((document.getElementById('event_address_attributes_zip_code') as HTMLInputElement).disabled).toBe(true);
    expect(document.getElementById('event-location-line')!.textContent).toBe('9 Oak Street, Unit 2, Santa Fe, NM 87501');
  });

  it('shows the fetch error when a prior address cannot be loaded', async () => {
    await loadForm();
    const jquery = await import('jquery');
    vi.spyOn(jquery.default, 'get').mockRejectedValue(new Error('not found'));

    const swallowUnhandledRejection = () => {};
    process.on('unhandledRejection', swallowUnhandledRejection);

    const select = document.getElementById('event_address_id') as HTMLInputElement;
    select.value = '42';
    select.dispatchEvent(new Event('change'));

    await vi.waitFor(() => {
      const error = document.getElementById('fetch-error')!;
      expect(error.hidden || error.style.display === 'none' || getComputedStyle(error).display === 'none').toBe(false);
    });
    process.off('unhandledRejection', swallowUnhandledRejection);
  });

  it('re-enables address fields when the prior address is cleared', async () => {
    await loadForm();

    const street = document.getElementById('event_address_attributes_street') as HTMLInputElement;
    street.disabled = true;

    const select = document.getElementById('event_address_id') as HTMLInputElement;
    select.value = '';
    select.dispatchEvent(new Event('change'));

    expect(street.disabled).toBe(false);
  });
});
