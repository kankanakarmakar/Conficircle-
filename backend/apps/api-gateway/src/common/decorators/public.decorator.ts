import { SetMetadata } from "@nestjs/common";

export const IS_PUBLIC_KEY = "conficircle:isPublic";

/** Marks a route (or controller) as accessible without a bearer token. */
export const Public = () => SetMetadata(IS_PUBLIC_KEY, true);
