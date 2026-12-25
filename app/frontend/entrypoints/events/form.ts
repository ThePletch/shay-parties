import flatpickrImport from "flatpickr";

import { refreshHeaderPhotoCrop } from '@/cropping.js';

import { configureDirectUpload } from '@/form.js';
import { withFetchProgressIndicator } from '@/remote-calls.js'

const addressAttributeToFormFieldMap = {
  street: "event_address_attributes_street",
  street2: "event_address_attributes_street2",
  city: "event_address_attributes_city",
  state: "event_address_attributes_state",
  zip_code: "event_address_attributes_zip_code"
};
type AddressAttribute = keyof typeof addressAttributeToFormFieldMap;
type AddressField = HTMLInputElement | HTMLSelectElement;

function forEachAddressAttribute(callback: (key: AddressAttribute) => void) {
  (Object.keys(addressAttributeToFormFieldMap) as AddressAttribute[]).forEach(callback);
}

function addressField(key: AddressAttribute): AddressField | null {
  return document.getElementById(addressAttributeToFormFieldMap[key]) as AddressField | null;
}

async function updateAddressProperties(addressId: string) {
  return withFetchProgressIndicator(async function () {
    const response = await fetch(`/addresses/${addressId}/`, {
      headers: {
        Accept: 'application/json',
      },
    });
    if (!response.ok) {
      throw new Error('address fetch failed');
    }
    const address = await response.json() as Record<AddressAttribute, string>;

    forEachAddressAttribute((key) => {
      const correspondingField = addressField(key);
      if (!correspondingField) {
        return;
      }
      correspondingField.value = address[key];
      correspondingField.disabled = true;
    });
    renderLocationSummary();
  });
}

function addressFieldValue(key: AddressAttribute) {
  return addressField(key)?.value.trim() ?? "";
}

function locationSummaryText() {
  const street = addressFieldValue("street");
  const unit = addressFieldValue("street2");
  const city = addressFieldValue("city");
  const state = addressFieldValue("state");
  const zipCode = addressFieldValue("zip_code");
  const firstLine = [street, unit].filter((part) => part.length > 0).join(", ");
  const cityState = [city, state].filter((part) => part.length > 0).join(", ");
  const secondLine = [cityState, zipCode].filter((part) => part.length > 0).join(" ");
  return [firstLine, secondLine].filter((part) => part.length > 0).join(", ");
}

function setHidden(id: string, hidden: boolean): void {
  const element = document.getElementById(id);
  if (element) {
    element.hidden = hidden;
  }
}

function renderLocationSummary() {
  const line = locationSummaryText();
  const filled = line.length > 0;
  const locationLine = document.getElementById("event-location-line");
  if (locationLine) {
    locationLine.textContent = line;
  }
  setHidden("event-location-filled", !filled);
  setHidden("event-location-add", filled);
}

function showLocationEditor() {
  setHidden("event-location-summary", true);
  setHidden("event-location-editor", false);
}

function hideLocationEditor() {
  renderLocationSummary();
  setHidden("event-location-editor", true);
  setHidden("event-location-summary", false);
}

function setCropOpen(open: boolean) {
  const button = document.getElementById("event-photo-crop-toggle");
  const crop = document.getElementById("event-photo-crop");
  if (!button || !crop) {
    return;
  }
  crop.hidden = !open;
  button.setAttribute("aria-expanded", open ? "true" : "false");
  const label = open ? button.dataset['hideLabel'] : button.dataset['showLabel'];
  if (label) {
    button.textContent = label;
  }
  if (open) {
    refreshHeaderPhotoCrop();
  }
}

function clearAddressProperties() {
  setHidden("fetch-error", true);

  forEachAddressAttribute((key) => {
    const correspondingField = addressField(key);
    if (correspondingField) {
      correspondingField.disabled = false;
    }
  });
}

function handleAddressChange() {
  const selectedId = (document.getElementById("event_address_id") as HTMLInputElement | HTMLSelectElement | null)?.value ?? "";
  if (selectedId === "") {
    clearAddressProperties();
  } else {
    void updateAddressProperties(selectedId);
  }
}

const flatpickr = typeof flatpickrImport === "function" ? flatpickrImport : flatpickrImport.default;

function initEventForm() {
  configureDirectUpload(true);

  flatpickr(
    '.datetimepicker',
    {
      enableTime: true,
      altInput: true,
      altFormat: "m/d/Y h:i K",
      dateFormat: 'Z',
      allowInput: true,
      allowInvalidPreload: false,
    }
  );

  const addressSelect = document.getElementById("event_address_id");
  if (addressSelect) {
    addressSelect.addEventListener('change', handleAddressChange);
    handleAddressChange();
  }

  document.getElementById("event-location-add")?.addEventListener("click", showLocationEditor);
  document.getElementById("event-location-change")?.addEventListener("click", showLocationEditor);
  document.getElementById("event-location-done")?.addEventListener("click", hideLocationEditor);

  document.getElementById("event_requires_testing")?.addEventListener("change", (event) => {
    setHidden("event-testing-help", !(event.target as HTMLInputElement).checked);
  });

  document.getElementById("event-photo-crop-toggle")?.addEventListener("click", () => {
    const crop = document.getElementById("event-photo-crop");
    setCropOpen(crop == null || crop.hidden !== false);
  });

  document.getElementById("event_photo")?.addEventListener("change", (event) => {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    if (!file) {
      return;
    }
    setHidden("event-photo-add", true);
    setHidden("event-photo-chosen", false);
    const photoName = document.getElementById("event-photo-name");
    if (photoName) {
      photoName.textContent = file.name;
    }
    const photoThumb = document.getElementById("event-photo-thumb") as HTMLImageElement | null;
    if (photoThumb) {
      photoThumb.src = URL.createObjectURL(file);
    }
    setCropOpen(true);
  });
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", initEventForm);
} else {
  initEventForm();
}
