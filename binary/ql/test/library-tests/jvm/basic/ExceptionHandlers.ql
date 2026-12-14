import binary

from Jvm::ExceptionHandler handler
select handler.getMethod().getFullyQualifiedName() as method, handler.getStartPC() as tryStart,
  handler.getEndPC() as tryEnd, handler.getHandlerPC() as handlerStart,
  handler.getCatchType() as catchType
