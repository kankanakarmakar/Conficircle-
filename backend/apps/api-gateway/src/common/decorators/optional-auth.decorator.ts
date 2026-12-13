import { SetMetadata } from "@nestjs/common";

export const IS_OPTIONAL_AUTH_KEY = "conficircle:isOptionalAuth";

/**
 * Marks a route as optionally authenticated. A missing token is allowed;
 * a token that is present must still be valid.
 */
export const OptionalAuth = () => SetMetadata(IS_OPTIONAL_AUTH_KEY, true);
