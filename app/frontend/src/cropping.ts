import { headerPhotoCropObjectPosition } from '@/header-photo-crop.js';

class CropAdjuster {
  private image: HTMLImageElement;

  private rawYOffset: number;
  private dragging: boolean;
  private imageLoaded: boolean;
  private parentDiv: HTMLElement;
  private rawDimensions: { height: number; width: number; } | undefined;

  constructor(image: HTMLImageElement, parentDiv: HTMLElement) {
    this.image = image;
    this.rawYOffset = -Number(this.image.dataset['initialYOffset'] ?? 0);
    this.dragging = false;
    this.imageLoaded = false;
    this.parentDiv = parentDiv;

    this.parentDiv.addEventListener('mousedown', (event) => {
      event.preventDefault();
      this.dragging = true;
    });
    this.parentDiv.addEventListener('mousemove', (event) => {
      if (this.dragging && this.imageLoaded) {
        this.shiftYOffset(event.movementY);
      }
    });
    window.addEventListener('mouseup', () => {
      this.dragging = false;
    });
    window.addEventListener('resize', () => {
      this.updateImageShift();
    });
  }

  get parentDivHeight() {
    return this.parentDiv.clientHeight;
  }

  scaleToNewImage(imageUrl: string, firstLoad: boolean = false) {
    this.imageLoaded = false;
    const image = new Image();
    image.onload = () => {
      this.rawDimensions = {
        height: image.height,
        width: image.width,
      };
      // Don't reset the offset on page load,
      // so we show the correct offset when editing
      // the form.
      if (!firstLoad) {
        this.rawYOffset = 0;
      }
      this.shiftYOffset(0);
      this.imageLoaded = true;
    }
    image.src = imageUrl;
  }

  heightShiftRange() {
    if (!this.rawDimensions) {
      throw new Error("Image not loaded yet");
    }

    return this.rawDimensions.height - (this.parentDivHeight / this.imageScaleFactor());
  }

  shiftYOffset(change: number) {
    if (this.imageScaleFactor() === 0) {
      // The crop frame has no width while it is hidden.
      return;
    }

    this.rawYOffset = Math.min(
      Math.max(
        -this.heightShiftRange(),
        this.rawYOffset + change / this.imageScaleFactor(),
      ),
      0,
    );
    const offsetField = document.getElementById('event_photo_crop_y_offset') as HTMLInputElement | null;
    if (offsetField) {
      offsetField.value = String(Math.round(-this.rawYOffset));
    }
    this.updateImageShift();
  }

  updateImageShift() {
    if (!this.rawDimensions) {
      return;
    }

    this.image.style.objectPosition = headerPhotoCropObjectPosition(
      -this.rawYOffset,
      this.parentDiv.clientWidth,
      this.rawDimensions.width,
    );
  }

  imageScaleFactor() {
    return this.parentDiv.clientWidth / (this.rawDimensions?.width ?? 1);
  }

  scaledImageHeight() {
    return (this.rawDimensions?.height ?? 0) * this.imageScaleFactor();
  }

  refresh() {
    if (!this.rawDimensions) {
      return;
    }
    this.shiftYOffset(0);
  }
}

let adjuster: CropAdjuster | undefined;

export function refreshHeaderPhotoCrop() {
  adjuster?.refresh();
}

function initHeaderPhotoCrop() {
  const preview = document.getElementById("photo-preview") as HTMLImageElement | null;
  if (!preview) {
    return;
  }

  const parentDiv = preview.closest('.event-photo-frame');
  if (!(parentDiv instanceof HTMLElement)) {
    return;
  }

  adjuster = new CropAdjuster(preview, parentDiv);

  function loadImagePreview(input: HTMLInputElement, firstLoad = false) {
    if (!adjuster || !preview) {
      return;
    }
    if (input.files != null && input.files.length > 0) {
      const src = URL.createObjectURL(input.files[0]!);
      adjuster.scaleToNewImage(src, firstLoad);
      preview.src = src;
    } else {
      const imageSrc = preview.getAttribute('src');
      if (!imageSrc) {
        return;
      }
      adjuster.scaleToNewImage(imageSrc, firstLoad);
    }
  }

  const eventPhotoInput = document.querySelector<HTMLInputElement>('input[type="file"]#event_photo');
  eventPhotoInput?.addEventListener('change', (event) => {
    loadImagePreview(event.target as HTMLInputElement, false);
  });

  if (eventPhotoInput) {
    loadImagePreview(eventPhotoInput, true);
  }
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", initHeaderPhotoCrop);
} else {
  initHeaderPhotoCrop();
}
