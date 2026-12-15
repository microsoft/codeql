import binary

from Jvm::FieldAccess access
select access.getEnclosingMethod().getFullyQualifiedName() as method,
  access.getMnemonic() as accessType, access.getFieldClassName() as fieldClass,
  access.getFieldName() as fieldName, access.getFieldDescriptor() as descriptor
