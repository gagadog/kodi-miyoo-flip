#include <stdio.h>
#include <SDL2/SDL_image.h>
int main(int argc, char **argv) {
    if (argc < 2) return 2;
    if (!(IMG_Init(IMG_INIT_PNG) & IMG_INIT_PNG)) {
        printf("IMG_Init fail: %s\n", IMG_GetError());
        return 3;
    }
    SDL_Surface *s = IMG_Load(argv[1]);
    if (!s) {
        printf("IMG_Load fail: %s\n", IMG_GetError());
        return 4;
    }
    printf("ok %dx%d bpp=%d\n", s->w, s->h, s->format->BitsPerPixel);
    SDL_FreeSurface(s);
    return 0;
}
